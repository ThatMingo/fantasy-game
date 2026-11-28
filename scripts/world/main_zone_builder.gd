class_name MainZoneBuilder
extends RefCounted
## Builds the rich, multi-district Main Zone medieval fantasy capital:
## 1. Sunlit Plaza & Market Quarter (Y = 0.0)
## 2. Canal & Artisan Terrace (twin arched bridges, Blacksmith, Stitching Shop, Tradesfolk Guild, Y = 1.4)
## 3. Guildhall & Residential Quarter (Adventurers' & Merchants' Guilds, Inn + Starting Home, 3 Home plots, Y = 2.4)
## 4. Training Grounds & PvP Arena Ward (west wing, Y = 0.0)
## 5. Adventurers' Gate (south exit to Sunlit Meadow, Fast Travel Wagon, Y = 0.0)
## Plus multi-tiered distant capital backdrop and full LAYER_WORLD collision.


static func build(parent: Node3D = null) -> Dictionary:
	var root: Node3D = Node3D.new()
	root.name = "MainZone"
	if parent != null:
		parent.add_child(root)

	var lantern_lights: Array[OmniLight3D] = []
	var emissive_materials: Array[StandardMaterial3D] = []
	var npc_spawns: Array[Dictionary] = []
	var enemy_spawns: Array[Dictionary] = []
	var practice_enemy_spawns: Array[Dictionary] = []
	var interactable_spawns: Array[Dictionary] = []
	var player_spawns: Array[Vector3] = [
		Vector3(-2.0, 0.2, -2.0),
		Vector3(2.0, 0.2, -2.0),
		Vector3(-2.0, 0.2, 1.5),
		Vector3(2.0, 0.2, 1.5),
	]

	var pvp_arena_bounds: AABB = AABB(Vector3(-46.0, -2.0, -16.0), Vector3(13.0, 10.0, 24.0))
	var training_grounds_bounds: AABB = AABB(Vector3(-32.0, -1.0, -18.0), Vector3(15.0, 8.0, 16.0))

	var subzone_regions: Array[Dictionary] = [
		{
			"zone_id": Terms.ZoneId.MAIN_ZONE,
			"subzone_id": Terms.SubzoneId.SUNLIT_PLAZA,
			"name": Terms.subzone_name(Terms.SubzoneId.SUNLIT_PLAZA),
			"min_pos": Vector3(-16.0, -1.0, -20.0),
			"max_pos": Vector3(10.5, 6.0, 10.0),
		},
		{
			"zone_id": Terms.ZoneId.MAIN_ZONE,
			"subzone_id": Terms.SubzoneId.MARKET_QUARTER,
			"name": Terms.subzone_name(Terms.SubzoneId.MARKET_QUARTER),
			"min_pos": Vector3(-16.0, -1.0, -20.0),
			"max_pos": Vector3(10.5, 6.0, -7.0),
		},
		{
			"zone_id": Terms.ZoneId.MAIN_ZONE,
			"subzone_id": Terms.SubzoneId.CANAL_TERRACE,
			"name": Terms.subzone_name(Terms.SubzoneId.CANAL_TERRACE),
			"min_pos": Vector3(10.5, -1.0, -22.0),
			"max_pos": Vector3(23.5, 6.0, 12.0),
		},
		{
			"zone_id": Terms.ZoneId.MAIN_ZONE,
			"subzone_id": Terms.SubzoneId.ARTISAN_TERRACE,
			"name": Terms.subzone_name(Terms.SubzoneId.ARTISAN_TERRACE),
			"min_pos": Vector3(23.5, 0.0, -22.0),
			"max_pos": Vector3(34.5, 6.0, 12.0),
		},
		{
			"zone_id": Terms.ZoneId.MAIN_ZONE,
			"subzone_id": Terms.SubzoneId.GUILDHALL_QUARTER,
			"name": Terms.subzone_name(Terms.SubzoneId.GUILDHALL_QUARTER),
			"min_pos": Vector3(-18.0, 1.0, -46.0),
			"max_pos": Vector3(24.0, 10.0, -22.0),
		},
		{
			"zone_id": Terms.ZoneId.MAIN_ZONE,
			"subzone_id": Terms.SubzoneId.TRAINING_GROUNDS,
			"name": Terms.subzone_name(Terms.SubzoneId.TRAINING_GROUNDS),
			"min_pos": training_grounds_bounds.position,
			"max_pos": training_grounds_bounds.position + training_grounds_bounds.size,
		},
		{
			"zone_id": Terms.ZoneId.MAIN_ZONE,
			"subzone_id": Terms.SubzoneId.PVP_ARENA,
			"name": Terms.subzone_name(Terms.SubzoneId.PVP_ARENA),
			"min_pos": pvp_arena_bounds.position,
			"max_pos": pvp_arena_bounds.position + pvp_arena_bounds.size,
		},
		{
			"zone_id": Terms.ZoneId.MAIN_ZONE,
			"subzone_id": Terms.SubzoneId.ADVENTURERS_GATE,
			"name": Terms.subzone_name(Terms.SubzoneId.ADVENTURERS_GATE),
			"min_pos": Vector3(-6.0, -1.0, 10.0),
			"max_pos": Vector3(6.0, 6.0, 20.0),
		},
	]

	# Shared stylized palette (warm sandstone, terracotta, cozy wood, lush greenery)
	var mat_plaza: StandardMaterial3D = MeshFactory.make_stone_material(Color(0.86, 0.73, 0.59))
	var mat_plaza_trim: StandardMaterial3D = MeshFactory.make_stone_material(Color(0.76, 0.61, 0.48))
	var mat_cobble_road: StandardMaterial3D = MeshFactory.make_stone_material(Color(0.68, 0.63, 0.56))
	var mat_stone_wall: StandardMaterial3D = MeshFactory.make_stone_material(Color(0.78, 0.72, 0.64))
	var mat_stone_dark: StandardMaterial3D = MeshFactory.make_stone_material(Color(0.56, 0.52, 0.48))
	var mat_plaster_cream: StandardMaterial3D = MeshFactory.make_matte_material(Color(0.95, 0.87, 0.76), 0.90)
	var mat_plaster_peach: StandardMaterial3D = MeshFactory.make_matte_material(Color(0.92, 0.77, 0.65), 0.90)
	var mat_terracotta_roof: StandardMaterial3D = MeshFactory.make_matte_material(Color(0.76, 0.36, 0.25), 0.86)
	var mat_slate_roof: StandardMaterial3D = MeshFactory.make_matte_material(Color(0.36, 0.42, 0.50), 0.86)
	var mat_wood: StandardMaterial3D = MeshFactory.make_wood_material(Color(0.46, 0.30, 0.19))
	var mat_wood_light: StandardMaterial3D = MeshFactory.make_wood_material(Color(0.64, 0.46, 0.30))
	var mat_foliage: StandardMaterial3D = MeshFactory.make_foliage_material(Color(0.32, 0.62, 0.26))
	var mat_foliage_bright: StandardMaterial3D = MeshFactory.make_foliage_material(Color(0.44, 0.72, 0.30))
	var mat_vine: StandardMaterial3D = MeshFactory.make_foliage_material(Color(0.26, 0.54, 0.24))
	var mat_banner_crimson: StandardMaterial3D = MeshFactory.make_matte_material(Color(0.74, 0.18, 0.20), 0.82)
	var mat_banner_azure: StandardMaterial3D = MeshFactory.make_matte_material(Color(0.22, 0.44, 0.76), 0.82)
	var mat_gold: StandardMaterial3D = MeshFactory.make_matte_material(Color(0.92, 0.74, 0.28), 0.38, 0.35)
	var mat_iron: StandardMaterial3D = MeshFactory.make_matte_material(Color(0.20, 0.21, 0.24), 0.55, 0.40)
	var mat_water: StandardMaterial3D = MeshFactory.make_water_material(Color(0.18, 0.58, 0.70, 0.84))
	var mat_canal_bed: StandardMaterial3D = MeshFactory.make_stone_material(Color(0.20, 0.34, 0.38))

	var mat_window_glow: StandardMaterial3D = MeshFactory.make_emissive_material(Color(1.0, 0.78, 0.38), 1.6)
	var mat_lantern_glow: StandardMaterial3D = MeshFactory.make_emissive_material(Color(1.0, 0.82, 0.44), 2.1)
	var mat_ember_glow: StandardMaterial3D = MeshFactory.make_emissive_material(Color(1.0, 0.48, 0.16), 2.2)
	emissive_materials.append(mat_window_glow)
	emissive_materials.append(mat_lantern_glow)
	emissive_materials.append(mat_ember_glow)

	var mats: Dictionary = {
		"plaza": mat_plaza,
		"plaza_trim": mat_plaza_trim,
		"cobble_road": mat_cobble_road,
		"stone_wall": mat_stone_wall,
		"stone_dark": mat_stone_dark,
		"plaster_cream": mat_plaster_cream,
		"plaster_peach": mat_plaster_peach,
		"terracotta_roof": mat_terracotta_roof,
		"slate_roof": mat_slate_roof,
		"wood": mat_wood,
		"wood_light": mat_wood_light,
		"foliage": mat_foliage,
		"foliage_bright": mat_foliage_bright,
		"vine": mat_vine,
		"banner_crimson": mat_banner_crimson,
		"banner_azure": mat_banner_azure,
		"gold": mat_gold,
		"iron": mat_iron,
		"water": mat_water,
		"canal_bed": mat_canal_bed,
		"window_glow": mat_window_glow,
		"lantern_glow": mat_lantern_glow,
		"ember_glow": mat_ember_glow,
	}

	# 1. Ground slabs & Sunlit Plaza / Market Quarter
	var ground_group: Node3D = Node3D.new()
	ground_group.name = "GroundAndTerraces"
	root.add_child(ground_group)

	# Sunlit Plaza & Market Quarter floor: X = -16.5..+10.5, Z = -22.5..+14.0 (top at Y = 0.0)
	_add_static_box(ground_group, "PlazaGround", Vector3(-3.0, -0.30, -4.25), Vector3(27.0, 0.60, 36.5), mat_plaza)
	# South Adventurers' Gate approach & exit road: X = -10..+10, Z = +14..+20 (top at Y = 0.0)
	_add_static_box(ground_group, "GateApproachFloor", Vector3(0.0, -0.30, 17.0), Vector3(20.0, 0.60, 6.0), mat_cobble_road)
	# Decorative cobblestone avenue strip from Guildhall stairs through gate (Z = -15.5..+20)
	_add_visual_box(ground_group, "GateAvenue", Vector3(0.0, 0.015, 2.25), Vector3(5.6, 0.03, 35.5), mat_cobble_road, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	# West Street linking Sunlit Plaza to Training Grounds & PvP Arena (Z = -6.5..-1.5)
	_add_visual_box(ground_group, "WestPromenadeRoad", Vector3(-20.0, 0.015, -4.0), Vector3(24.0, 0.03, 4.4), mat_cobble_road, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)

	# Circular floral mosaic medallion at (0, 0.02, -4)
	_build_mosaic_medallion(ground_group, Vector3(0.0, 0.02, -4.0), mat_plaza_trim, mat_plaster_cream, mat_banner_crimson, mat_gold)

	# 2. Canal & Artisan Terrace (District 2)
	MainZoneDistricts.build_canal_and_artisan_terrace(root, ground_group, mats, lantern_lights)

	# 3. Guildhall & Residential Quarter (District 3)
	MainZoneDistricts.build_guildhall_and_residential_quarter(root, ground_group, mats, lantern_lights)

	# 4. Training Grounds & PvP Arena Ward (District 4)
	MainZoneDistricts.build_training_and_pvp_ward(root, ground_group, mats, lantern_lights)

	# 5. Sunlit Plaza & Market Quarter Shops, Bank, Species Shop & Props
	var buildings_group: Node3D = Node3D.new()
	buildings_group.name = "PlazaBuildingsAndMarket"
	root.add_child(buildings_group)

	var mat_stall_red: StandardMaterial3D = MeshFactory.make_matte_material(Color(0.82, 0.22, 0.20), 0.85)
	var mat_stall_cream: StandardMaterial3D = MeshFactory.make_matte_material(Color(0.96, 0.92, 0.82), 0.85)
	var mat_stall_green: StandardMaterial3D = MeshFactory.make_matte_material(Color(0.18, 0.50, 0.28), 0.85)
	var mat_stall_lavender: StandardMaterial3D = MeshFactory.make_matte_material(Color(0.62, 0.44, 0.80), 0.85)
	var mat_stall_teal: StandardMaterial3D = MeshFactory.make_matte_material(Color(0.20, 0.58, 0.64), 0.85)

	# 3 Striped Market Stalls flanking central grand avenue (leaving X = -2.8..+2.8 clear!)
	_build_market_stall(buildings_group, "FruitStall", Vector3(-10.5, 0.0, -11.5), mat_wood, mat_stall_red, mat_stall_cream, "fruit")
	_build_market_stall(buildings_group, "BookStall", Vector3(-5.2, 0.0, -11.5), mat_wood, mat_stall_green, mat_stall_green, "books")
	_build_market_stall(buildings_group, "FlowerStall", Vector3(5.8, 0.0, -11.5), mat_wood, mat_stall_lavender, mat_stall_cream, "flowers")

	# Potion Vendor stall along west plaza edge (-13.8, 0, -4.5)
	_build_potion_vendor_stall(buildings_group, Vector3(-13.8, 0.0, -4.5), mat_wood, mat_stall_teal, mat_stall_cream, mat_ember_glow)

	# Bank Counter (10 shared slots) along north-west Market Quarter (-10.5, 0, -18.5)
	_build_bank_pavilion(buildings_group, Vector3(-10.5, 0.0, -18.5), mat_stone_wall, mat_stone_dark, mat_wood, mat_gold, mat_banner_azure)

	# Species-Changing Shop stall along north-east Market Quarter (+6.5, 0, -18.5)
	_build_species_shop_pavilion(buildings_group, Vector3(6.5, 0.0, -18.5), mat_plaster_cream, mat_stall_lavender, mat_wood, mat_gold, mat_window_glow)

	# Plaza lanterns, trees, flower planters & banners
	var props_group: Node3D = Node3D.new()
	props_group.name = "PlazaPropsAndLanterns"
	root.add_child(props_group)

	var lantern_positions: Array[Vector3] = [
		Vector3(-13.2, 0.0, -9.2),
		Vector3(8.2, 0.0, -9.2),
		Vector3(10.25, 0.0, -6.4),
		Vector3(10.25, 0.0, -1.6),
		Vector3(10.25, 0.0, -13.6),
		Vector3(10.25, 0.0, -18.4),
		Vector3(-4.2, 0.0, 10.5),
		Vector3(4.2, 0.0, 10.5),
	]
	for idx: int in range(lantern_positions.size()):
		_build_iron_lantern(props_group, "PlazaLantern_%d" % idx, lantern_positions[idx], mat_iron, mat_lantern_glow, lantern_lights)

	_build_plaza_tree_planter(props_group, "TreePlanterNW", Vector3(-14.2, 0.0, -11.5), mat_stone_wall, mat_wood, mat_foliage_bright)
	_build_plaza_tree_planter(props_group, "TreePlanterCanal", Vector3(7.4, 0.0, -0.5), mat_stone_wall, mat_wood, mat_foliage)
	_build_plaza_tree_planter(props_group, "TreePlanterSW", Vector3(-12.5, 0.0, 5.5), mat_stone_wall, mat_wood, mat_foliage_bright)

	_build_banner_post(props_group, "PlazaBannerSouth", Vector3(-5.0, 0.0, 5.5), mat_iron, mat_banner_crimson, mat_gold)
	_build_banner_post(props_group, "PlazaBannerNorth", Vector3(8.8, 0.0, -14.2), mat_iron, mat_banner_crimson, mat_gold)
	_build_crate_cluster(props_group, Vector3(-14.2, 0.0, -15.2), mat_wood, mat_wood_light)
	_build_flower_box(props_group, Vector3(-7.8, 0.0, -11.5), mat_wood, mat_foliage_bright)
	_build_flower_box(props_group, Vector3(3.4, 0.0, -11.5), mat_wood, mat_foliage_bright)

	# 6. Adventurers' Gate (District 5: Z = +10 .. +20, X = -6 .. +6)
	var gate_group: Node3D = Node3D.new()
	gate_group.name = "AdventurersGate"
	root.add_child(gate_group)

	_build_adventurers_gate(gate_group, mat_stone_wall, mat_stone_dark, mat_wood, mat_banner_crimson, mat_gold, mat_iron, mat_lantern_glow, lantern_lights)

	# 7. City Boundaries & Natural Enclosures (leaving Adventurers' Gate X = -4.5..4.5 open south!)
	var bounds_group: Node3D = Node3D.new()
	bounds_group.name = "NaturalBoundaries"
	root.add_child(bounds_group)

	_add_static_box(bounds_group, "NorthGuildBoundary", Vector3(3.0, 3.8, -46.8), Vector3(44.0, 4.0, 1.6), mat_stone_dark, false)
	_add_static_box(bounds_group, "NorthWestWardBoundary", Vector3(-33.0, 1.5, -21.2), Vector3(30.5, 3.0, 1.6), mat_stone_dark, false)
	_add_static_box(bounds_group, "NorthArtisanParapet", Vector3(29.4, 1.85, -22.2), Vector3(10.2, 0.90, 0.6), mat_stone_wall)
	_add_static_box(bounds_group, "GuildWestBoundary", Vector3(-18.8, 3.8, -34.0), Vector3(1.6, 4.0, 26.0), mat_stone_dark, false)
	_add_static_box(bounds_group, "GuildEastBoundary", Vector3(24.8, 3.8, -34.5), Vector3(1.6, 4.0, 25.0), mat_stone_dark, false)
	_add_static_box(bounds_group, "WestBoundary", Vector3(-48.0, 1.5, -3.5), Vector3(1.6, 3.0, 36.0), mat_stone_dark, false)
	_add_static_box(bounds_group, "EastTerraceParapet", Vector3(34.2, 1.85, -4.75), Vector3(0.8, 0.9, 35.5), mat_stone_wall)
	_add_static_box(bounds_group, "SouthWallWest", Vector3(-27.3, 1.2, 14.5), Vector3(41.4, 2.4, 1.8), mat_stone_wall)
	_add_static_box(bounds_group, "SouthWallEast", Vector3(20.55, 1.5, 14.5), Vector3(27.9, 3.0, 1.8), mat_stone_wall)
	_build_hedge_row(bounds_group, Vector3(-13.5, 0.0, 12.8), 14.0, mat_foliage)
	_build_hedge_row(bounds_group, Vector3(14.5, 0.0, 12.8), 14.0, mat_foliage)

	# 8. Multi-tiered Capital Backdrop
	MainZoneDistricts.build_capital_backdrop(root, mats)

	# 9. Lively Animal NPC Spawns (16 distinct NPCs across all 5 districts)
	_populate_npc_spawns(npc_spawns)

	# 10. Practice Enemy Marker (Training Grounds)
	var practice_enemy: Dictionary = {
		"id": "training_practice_slime",
		"enemy_type": "bramble_slime",
		"position": Vector3(-27.5, 0.0, -11.0),
		"zone_id": Terms.ZoneId.MAIN_ZONE,
		"subzone_id": Terms.SubzoneId.TRAINING_GROUNDS,
		"is_objective_target": false,
		"is_practice_enemy": true,
	}
	enemy_spawns.append(practice_enemy)
	practice_enemy_spawns.append(practice_enemy.duplicate())

	# 11. Interactive Markers (preserving main_training_dummy first & main_zone_gate at exact coords)
	_populate_interactable_spawns(interactable_spawns)

	return {
		"root": root,
		"lantern_lights": lantern_lights,
		"emissive_materials": emissive_materials,
		"npc_spawns": npc_spawns,
		"enemy_spawns": enemy_spawns,
		"practice_enemy_spawns": practice_enemy_spawns,
		"interactable_spawns": interactable_spawns,
		"player_spawns": player_spawns,
		"subzone_regions": subzone_regions,
		"pvp_arena_bounds": pvp_arena_bounds,
		"training_grounds_bounds": training_grounds_bounds,
	}


static func _populate_npc_spawns(npc_spawns: Array[Dictionary]) -> void:
	npc_spawns.append({
		"id": "pippin_grocer",
		"name": "Pippin",
		"role": "Fruit Merchant",
		"npc_role": "merchant",
		"species": Terms.SpeciesId.RABBIT,
		"position": Vector3(-10.5, 0.0, -9.8),
		"facing_yaw": 0.0,
		"dialogue": "Fresh sun-ripened oranges! Stock up before heading past the gate.",
		"dialogue_lines": [
			"Fresh sun-ripened oranges! Stock up before heading past the gate.",
			"Safe-haven potion refills right here in Sunlit Plaza!",
		],
		"has_full_dialogue": false,
		"subzone_id": Terms.SubzoneId.MARKET_QUARTER,
	})
	npc_spawns.append({
		"id": "bramble_scribe",
		"name": "Bramble",
		"role": "Guild Chronicler",
		"npc_role": "guild_steward",
		"species": Terms.SpeciesId.OWL,
		"position": Vector3(-5.2, 0.0, -9.8),
		"facing_yaw": 0.0,
		"dialogue": "Every Story Arc begins with a single page. Have you visited the Collapsed Statue?",
		"dialogue_lines": [
			"Every Story Arc begins with a single page. Have you visited the Collapsed Statue?",
			"Speak with the stewards up the Grand Stairway in Guildhall Quarter for repeatable contracts.",
		],
		"has_full_dialogue": true,
		"subzone_id": Terms.SubzoneId.MARKET_QUARTER,
	})
	npc_spawns.append({
		"id": "petal_florist",
		"name": "Petal",
		"role": "Florist",
		"npc_role": "townsfolk",
		"species": Terms.SpeciesId.CAT,
		"position": Vector3(5.8, 0.0, -9.8),
		"facing_yaw": 0.0,
		"dialogue": "Meadow blooms smell sweetest right after dawn!",
		"dialogue_lines": [
			"Meadow blooms smell sweetest right after dawn!",
			"Window planters brighten up any Cottage or Manor garden.",
		],
		"has_full_dialogue": false,
		"subzone_id": Terms.SubzoneId.MARKET_QUARTER,
	})
	npc_spawns.append({
		"id": "sage_apothecary",
		"name": "Sage",
		"role": "Potion Vendor",
		"npc_role": "merchant",
		"species": Terms.SpeciesId.FOX,
		"position": Vector3(-12.2, 0.0, -4.5),
		"facing_yaw": 1.57,
		"dialogue": "Need Healing Potions refilled? Capital prices are gentle on adventurers!",
		"dialogue_lines": [
			"Need Healing Potions refilled? Capital prices are gentle on adventurers!",
			"Refilling in the Main Zone costs far less than buying from wild camps.",
		],
		"has_full_dialogue": false,
		"subzone_id": Terms.SubzoneId.SUNLIT_PLAZA,
	})
	npc_spawns.append({
		"id": "vaultkeeper_barnaby",
		"name": "Barnaby",
		"role": "Banker",
		"npc_role": "banker",
		"species": Terms.SpeciesId.BADGER,
		"position": Vector3(-10.5, 0.0, -16.0),
		"facing_yaw": 0.0,
		"dialogue": "Ten shared Bank slots ready to safeguard treasures across all your characters!",
		"dialogue_lines": [
			"Ten shared Bank slots ready to safeguard treasures across all your characters!",
			"Your Personal Storage chests at home stay private to each adventurer.",
		],
		"has_full_dialogue": false,
		"subzone_id": Terms.SubzoneId.MARKET_QUARTER,
	})
	npc_spawns.append({
		"id": "stylist_mallow",
		"name": "Mallow",
		"role": "Species Stylist",
		"npc_role": "species_shop",
		"species": Terms.SpeciesId.CAT,
		"position": Vector3(6.5, 0.0, -16.0),
		"facing_yaw": 0.0,
		"dialogue": "Fancy trying a new look? Switching to any unlocked species is always free!",
		"dialogue_lines": [
			"Fancy trying a new look? Switching to any unlocked species is always free!",
			"All your gear, Attributes, and Abilities remain completely untouched.",
		],
		"has_full_dialogue": false,
		"subzone_id": Terms.SubzoneId.MARKET_QUARTER,
	})
	npc_spawns.append({
		"id": "guild_instructor",
		"name": "Sergeant Oak",
		"role": "Training Master",
		"npc_role": "guild_steward",
		"species": Terms.SpeciesId.BEAR,
		"position": Vector3(19.2, 1.4, -7.0),
		"facing_yaw": -0.4,
		"dialogue": "Test your weapons and Cooperative Ability Synergies on the dummy anytime!",
		"dialogue_lines": [
			"Test your weapons and Cooperative Ability Synergies on the dummy anytime!",
			"Cross west of Sunlit Plaza for the full Training Grounds and PvP Arena!",
		],
		"has_full_dialogue": true,
		"subzone_id": Terms.SubzoneId.CANAL_TERRACE,
	})
	npc_spawns.append({
		"id": "anvil_flint",
		"name": "Flint",
		"role": "Master Blacksmith",
		"npc_role": "blacksmith",
		"species": Terms.SpeciesId.BOAR,
		"position": Vector3(26.2, 1.4, -8.5),
		"facing_yaw": -1.57,
		"dialogue": "Bring learned recipes and crafting materials—my forge never misses an upgrade!",
		"dialogue_lines": [
			"Bring learned recipes and crafting materials—my forge never misses an upgrade!",
			"Upgrading gear here is 100% reliable; no blade ever breaks on my anvil.",
		],
		"has_full_dialogue": true,
		"subzone_id": Terms.SubzoneId.ARTISAN_TERRACE,
	})
	npc_spawns.append({
		"id": "tailor_thimble",
		"name": "Thimble",
		"role": "Tailor & Stitcher",
		"npc_role": "stitching_shop",
		"species": Terms.SpeciesId.RABBIT,
		"position": Vector3(26.2, 1.4, 2.5),
		"facing_yaw": -1.57,
		"dialogue": "Catalogue favorite gear appearances here—shared across all your characters!",
		"dialogue_lines": [
			"Catalogue favorite gear appearances here—shared across all your characters!",
			"Cataloguing consumes the piece, then you can restyle matching gear anytime for Gold.",
		],
		"has_full_dialogue": false,
		"subzone_id": Terms.SubzoneId.ARTISAN_TERRACE,
	})
	npc_spawns.append({
		"id": "tradesfolk_steward",
		"name": "Alder",
		"role": "Tradesfolk Guild Steward",
		"npc_role": "tradesfolk_guild",
		"species": Terms.SpeciesId.BADGER,
		"position": Vector3(28.5, 1.4, -14.2),
		"facing_yaw": 0.0,
		"dialogue": "Smiths, carpenters, and bakers keep the kingdom moving. Care for a Guild Contract?",
		"dialogue_lines": [
			"Smiths, carpenters, and bakers keep the kingdom moving. Care for a Guild Contract?",
			"Tradesfolk contracts reward Gold, XP, and prized crafting ingredients.",
		],
		"has_full_dialogue": true,
		"subzone_id": Terms.SubzoneId.ARTISAN_TERRACE,
	})
	npc_spawns.append({
		"id": "adventurers_steward",
		"name": "Commander Lyra",
		"role": "Adventurers' Guild Steward",
		"npc_role": "guild_steward",
		"species": Terms.SpeciesId.FOX,
		"position": Vector3(-8.5, 2.4, -26.5),
		"facing_yaw": 0.0,
		"dialogue": "Welcome to the Adventurers' Guild! Check the board for field contracts and Zone news.",
		"dialogue_lines": [
			"Welcome to the Adventurers' Guild! Check the board for field contracts and Zone news.",
			"Difficulty ratings are honest field assessments—prepare wisely before tackling Elite packs!",
		],
		"has_full_dialogue": true,
		"subzone_id": Terms.SubzoneId.GUILDHALL_QUARTER,
	})
	npc_spawns.append({
		"id": "merchants_steward",
		"name": "Gideon",
		"role": "Merchants' Guild Steward",
		"npc_role": "merchants_guild",
		"species": Terms.SpeciesId.OWL,
		"position": Vector3(2.5, 2.4, -26.5),
		"facing_yaw": 0.0,
		"dialogue": "Caravan routes are humming! Take a Merchants' Guild delivery contract whenever you travel.",
		"dialogue_lines": [
			"Caravan routes are humming! Take a Merchants' Guild delivery contract whenever you travel.",
			"Membership is always voluntary—merchants and adventurers trade as partners.",
		],
		"has_full_dialogue": true,
		"subzone_id": Terms.SubzoneId.GUILDHALL_QUARTER,
	})
	npc_spawns.append({
		"id": "real_estate_wren",
		"name": "Wren",
		"role": "Property Steward",
		"npc_role": "real_estate",
		"species": Terms.SpeciesId.RABBIT,
		"position": Vector3(-15.4, 2.4, -26.8),
		"facing_yaw": 0.3,
		"dialogue": "Looking for a Cottage, Townhouse, or Manor? Walk up Residential Lane to preview each plot!",
		"dialogue_lines": [
			"Looking for a Cottage, Townhouse, or Manor? Walk up Residential Lane to preview each plot!",
			"Your Starting Home above the Cozy Inn is always yours, and Personal Storage links across all homes.",
		],
		"has_full_dialogue": true,
		"subzone_id": Terms.SubzoneId.GUILDHALL_QUARTER,
	})
	npc_spawns.append({
		"id": "captain_rowan",
		"name": "Captain Rowan",
		"role": "Gate Warden",
		"npc_role": "guild_steward",
		"species": Terms.SpeciesId.STAG,
		"position": Vector3(-4.0, 0.0, 11.2),
		"facing_yaw": 0.4,
		"dialogue": "Thorn boars and a Briar Warden have claimed the Overlook in Sunlit Meadow. Stay sharp!",
		"dialogue_lines": [
			"Thorn boars and a Briar Warden have claimed the Overlook in Sunlit Meadow. Stay sharp!",
			"Use the Fast Travel Wagon nearby once you discover Caravan Camp further south.",
		],
		"has_full_dialogue": true,
		"subzone_id": Terms.SubzoneId.ADVENTURERS_GATE,
	})
	npc_spawns.append({
		"id": "strolling_moss",
		"name": "Moss",
		"role": "Townsfolk",
		"npc_role": "townsfolk",
		"species": Terms.SpeciesId.BEAR,
		"position": Vector3(5.5, 0.0, 3.0),
		"facing_yaw": -1.2,
		"dialogue": "Nothing beats a quiet afternoon stroll around Sunlit Plaza!",
		"dialogue_lines": [
			"Nothing beats a quiet afternoon stroll around Sunlit Plaza!",
			"Have you crossed the twin stone bridges to see Flint's forge?",
		],
		"has_full_dialogue": false,
		"patrol_waypoints": [
			Vector3(5.5, 0.0, 3.0),
			Vector3(-6.0, 0.0, 3.0),
			Vector3(-6.0, 0.0, -6.5),
			Vector3(5.5, 0.0, -6.5),
		],
		"subzone_id": Terms.SubzoneId.SUNLIT_PLAZA,
	})
	npc_spawns.append({
		"id": "strolling_finn",
		"name": "Finn",
		"role": "Townsfolk",
		"npc_role": "townsfolk",
		"species": Terms.SpeciesId.FOX,
		"position": Vector3(-5.0, 2.4, -35.8),
		"facing_yaw": 1.57,
		"dialogue": "Rosebush Cottage has the brightest flower beds on Residential Lane!",
		"dialogue_lines": [
			"Rosebush Cottage has the brightest flower beds on Residential Lane!",
			"Every home above the Inn Room comes with its own garden to decorate.",
		],
		"has_full_dialogue": false,
		"patrol_waypoints": [
			Vector3(-12.0, 2.4, -35.8),
			Vector3(0.5, 2.4, -35.8),
			Vector3(14.0, 2.4, -35.8),
			Vector3(0.5, 2.4, -35.8),
		],
		"subzone_id": Terms.SubzoneId.GUILDHALL_QUARTER,
	})


static func _populate_interactable_spawns(interactable_spawns: Array[Dictionary]) -> void:
	# Keep main_training_dummy first at (21.0, 1.4, -4.0) for test_world.gd & test_integration.gd
	interactable_spawns.append({
		"id": "main_training_dummy",
		"type": "training_dummy",
		"position": Vector3(21.0, 1.4, -4.0),
		"subzone_id": Terms.SubzoneId.CANAL_TERRACE,
		"metadata": {"label": "Training Dummy"},
	})
	interactable_spawns.append({
		"id": "main_zone_gate",
		"type": "fast_travel_wagon",
		"position": Vector3(4.5, 0.0, 11.5),
		"subzone_id": Terms.SubzoneId.ADVENTURERS_GATE,
		"metadata": {"fast_travel_id": "main_zone_gate", "label": "Fast Travel Wagon"},
	})
	# Training Grounds Dummies
	interactable_spawns.append({
		"id": "training_dummy_west_a",
		"type": "training_dummy",
		"position": Vector3(-22.5, 0.0, -8.5),
		"subzone_id": Terms.SubzoneId.TRAINING_GROUNDS,
		"metadata": {"label": "Training Dummy (Melee)"},
	})
	interactable_spawns.append({
		"id": "training_dummy_west_b",
		"type": "training_dummy",
		"position": Vector3(-22.5, 0.0, -13.5),
		"subzone_id": Terms.SubzoneId.TRAINING_GROUNDS,
		"metadata": {"label": "Training Dummy (Ranged/Magic)"},
	})
	# Market Quarter Bank & Species Shop
	interactable_spawns.append({
		"id": "main_bank_chest",
		"type": "bank_chest",
		"position": Vector3(-11.8, 0.0, -17.2),
		"subzone_id": Terms.SubzoneId.MARKET_QUARTER,
		"metadata": {"label": "Shared Bank Vault (10 Slots)", "slots": 10},
	})
	interactable_spawns.append({
		"id": "species_shop_mirror",
		"type": "species_mirror",
		"position": Vector3(7.8, 0.0, -17.2),
		"subzone_id": Terms.SubzoneId.MARKET_QUARTER,
		"metadata": {"label": "Species-Changing Mirror"},
	})
	# Artisan Terrace Crafting & Stitching
	interactable_spawns.append({
		"id": "blacksmith_anvil",
		"type": "crafting_anvil",
		"position": Vector3(27.5, 1.4, -8.5),
		"subzone_id": Terms.SubzoneId.ARTISAN_TERRACE,
		"metadata": {"label": "Blacksmith Forge & Anvil"},
	})
	interactable_spawns.append({
		"id": "tailor_stitching_counter",
		"type": "stitching_counter",
		"position": Vector3(27.5, 1.4, 2.5),
		"subzone_id": Terms.SubzoneId.ARTISAN_TERRACE,
		"metadata": {"label": "Stitching Shop Counter"},
	})
	# Guild Contract Boards
	interactable_spawns.append({
		"id": "tradesfolk_guild_board",
		"type": "guild_board",
		"position": Vector3(28.5, 1.4, -15.5),
		"subzone_id": Terms.SubzoneId.ARTISAN_TERRACE,
		"metadata": {"label": "Tradesfolk Guild Board", "guild_id": Terms.GuildId.TRADESFOLK_GUILD},
	})
	interactable_spawns.append({
		"id": "adventurers_guild_board",
		"type": "guild_board",
		"position": Vector3(-8.5, 2.4, -27.8),
		"subzone_id": Terms.SubzoneId.GUILDHALL_QUARTER,
		"metadata": {"label": "Adventurers' Guild Board", "guild_id": Terms.GuildId.ADVENTURERS_GUILD},
	})
	interactable_spawns.append({
		"id": "merchants_guild_board",
		"type": "guild_board",
		"position": Vector3(2.5, 2.4, -27.8),
		"subzone_id": Terms.SubzoneId.GUILDHALL_QUARTER,
		"metadata": {"label": "Merchants' Guild Board", "guild_id": Terms.GuildId.MERCHANTS_GUILD},
	})
	# Physical Home Doors (Starting Inn Room + 3 Purchasable Homes)
	interactable_spawns.append({
		"id": "home_door_starting_inn",
		"type": "home_door",
		"position": Vector3(13.5, 2.4, -28.0),
		"subzone_id": Terms.SubzoneId.GUILDHALL_QUARTER,
		"metadata": {"label": "Starting Inn Room", "home_id": "starting_inn_room", "home_tier": Terms.HomeTier.STARTING_INN_ROOM},
	})
	interactable_spawns.append({
		"id": "home_door_cottage",
		"type": "home_door",
		"position": Vector3(-12.0, 2.4, -37.2),
		"subzone_id": Terms.SubzoneId.GUILDHALL_QUARTER,
		"metadata": {"label": "Rosebush Cottage", "home_id": "rosebush_cottage", "home_tier": Terms.HomeTier.COTTAGE},
	})
	interactable_spawns.append({
		"id": "home_door_townhouse",
		"type": "home_door",
		"position": Vector3(0.5, 2.4, -37.2),
		"subzone_id": Terms.SubzoneId.GUILDHALL_QUARTER,
		"metadata": {"label": "Sunstone Townhouse", "home_id": "sunstone_townhouse", "home_tier": Terms.HomeTier.TOWNHOUSE},
	})
	interactable_spawns.append({
		"id": "home_door_manor",
		"type": "home_door",
		"position": Vector3(14.0, 2.4, -37.2),
		"subzone_id": Terms.SubzoneId.GUILDHALL_QUARTER,
		"metadata": {"label": "Grand Oak Manor", "home_id": "grand_oak_manor", "home_tier": Terms.HomeTier.MANOR},
	})


# ---------------------------------------------------------------------------
# Preserved Static Helper APIs (used by WildZoneBuilder & local Plaza props)
# ---------------------------------------------------------------------------

static func _add_static_box(
	parent: Node3D,
	node_name: String,
	center: Vector3,
	size: Vector3,
	mat: Material,
	visible_mesh: bool = true
) -> StaticBody3D:
	return MainZoneDistricts.add_static_box(parent, node_name, center, size, mat, visible_mesh)


static func _add_visual_box(
	parent: Node3D,
	node_name: String,
	center: Vector3,
	size: Vector3,
	mat: Material,
	shadow: GeometryInstance3D.ShadowCastingSetting = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
) -> MeshInstance3D:
	return MainZoneDistricts.add_visual_box(parent, node_name, center, size, mat, shadow)


static func _add_sloped_ramp(
	parent: Node3D,
	node_name: String,
	start_pos: Vector3,
	end_pos: Vector3,
	width_z: float,
	mat: Material
) -> void:
	MainZoneDistricts.add_sloped_ramp(parent, node_name, start_pos, end_pos, width_z, mat)


static func _build_townhouse(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	size: Vector3,
	mat_wall: Material,
	mat_roof: Material,
	mat_wood: Material,
	mat_window: Material,
	mat_vine: Material
) -> void:
	MainZoneDistricts.build_townhouse(parent, node_name, pos, size, mat_wall, mat_roof, mat_wood, mat_window, mat_vine)


static func _build_iron_lantern(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	mat_iron: Material,
	mat_glow: Material,
	lantern_lights: Array[OmniLight3D]
) -> void:
	MainZoneDistricts.build_iron_lantern(parent, node_name, pos, mat_iron, mat_glow, lantern_lights)


static func _build_plaza_tree_planter(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	mat_stone: Material,
	mat_wood: Material,
	mat_leaf: Material
) -> void:
	MainZoneDistricts.build_plaza_tree_planter(parent, node_name, pos, mat_stone, mat_wood, mat_leaf)


static func _build_banner_post(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	mat_iron: Material,
	mat_crimson: Material,
	mat_gold: Material
) -> void:
	MainZoneDistricts.build_banner_post(parent, node_name, pos, mat_iron, mat_crimson, mat_gold)


static func _build_mosaic_medallion(
	parent: Node3D,
	center: Vector3,
	mat_ring: Material,
	mat_cream: Material,
	mat_rose: Material,
	mat_gold: Material
) -> void:
	var group: Node3D = Node3D.new()
	group.name = "FloralMosaicMedallion"
	group.position = center
	parent.add_child(group)

	var outer: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_cylinder(3.2, 3.2, 0.03, 18), mat_ring, "OuterRing", GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	group.add_child(outer)

	var inner: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_cylinder(2.5, 2.5, 0.04, 18), mat_cream, "InnerDisk", GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	group.add_child(inner)

	for i: int in range(8):
		var angle: float = float(i) * (TAU / 8.0)
		var petal: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_box(Vector3(0.45, 0.05, 1.55)), mat_rose, "Petal_%d" % i, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		petal.position = Vector3(sin(angle) * 1.15, 0.01, cos(angle) * 1.15)
		petal.rotation.y = angle
		group.add_child(petal)

	var core: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_cylinder(0.48, 0.48, 0.06, 12), mat_gold, "CenterStar", GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	group.add_child(core)


static func _build_market_stall(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	mat_wood: Material,
	mat_awning_a: Material,
	mat_awning_b: Material,
	theme: String
) -> void:
	var stall: Node3D = Node3D.new()
	stall.name = node_name
	stall.position = pos
	parent.add_child(stall)

	_add_static_box(stall, "Counter", Vector3(0.0, 0.50, 0.35), Vector3(3.2, 1.0, 1.0), mat_wood)
	for x_post: float in [-1.45, 1.45]:
		_add_visual_box(stall, "PostFront", Vector3(x_post, 1.25, 0.78), Vector3(0.14, 2.5, 0.14), mat_wood)
		_add_visual_box(stall, "PostBack", Vector3(x_post, 1.35, -0.78), Vector3(0.14, 2.7, 0.14), mat_wood)

	var stripe_count: int = 6
	var stripe_w: float = 3.4 / float(stripe_count)
	for i: int in range(stripe_count):
		var mat_s: Material = mat_awning_a if (i % 2 == 0) else mat_awning_b
		var x_s: float = -1.7 + stripe_w * (float(i) + 0.5)
		var stripe: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_box(Vector3(stripe_w, 0.10, 1.9)), mat_s, "AwningStripe_%d" % i)
		stripe.position = Vector3(x_s, 2.52, 0.05)
		stripe.rotation.x = 0.24
		stall.add_child(stripe)

	if theme == "fruit":
		var mat_orange: StandardMaterial3D = MeshFactory.make_matte_material(Color(0.98, 0.58, 0.14), 0.7)
		var mat_apple: StandardMaterial3D = MeshFactory.make_matte_material(Color(0.86, 0.20, 0.18), 0.7)
		for i: int in range(5):
			var fx: float = -1.0 + float(i) * 0.5
			var fruit: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_sphere(0.18, 6, 4), mat_orange if i % 2 == 0 else mat_apple, "Fruit_%d" % i)
			fruit.position = Vector3(fx, 1.12, 0.35)
			stall.add_child(fruit)
	elif theme == "books":
		var book_colors: Array[Color] = [
			Color(0.82, 0.24, 0.24),
			Color(0.26, 0.48, 0.78),
			Color(0.88, 0.70, 0.24),
			Color(0.32, 0.64, 0.38),
			Color(0.62, 0.36, 0.74),
		]
		for i: int in range(8):
			var mat_book: StandardMaterial3D = MeshFactory.make_matte_material(book_colors[i % book_colors.size()], 0.8)
			_add_visual_box(stall, "Book_%d" % i, Vector3(-1.05 + float(i) * 0.30, 1.18, 0.32), Vector3(0.18, 0.36, 0.26), mat_book)
	else:
		var flower_colors: Array[Color] = [
			Color(0.95, 0.45, 0.66),
			Color(0.98, 0.84, 0.32),
			Color(0.72, 0.52, 0.94),
		]
		for i: int in range(6):
			var mat_fl: StandardMaterial3D = MeshFactory.make_matte_material(flower_colors[i % flower_colors.size()], 0.75)
			var bloom: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_sphere(0.22, 6, 4), mat_fl, "Bloom_%d" % i)
			bloom.position = Vector3(-1.1 + float(i) * 0.44, 1.15, 0.35)
			stall.add_child(bloom)


static func _build_potion_vendor_stall(
	parent: Node3D,
	pos: Vector3,
	mat_wood: Material,
	mat_awning_a: Material,
	mat_awning_b: Material,
	mat_glow: Material
) -> void:
	var stall: Node3D = Node3D.new()
	stall.name = "PotionVendorStall"
	stall.position = pos
	parent.add_child(stall)

	_add_static_box(stall, "Counter", Vector3(0.4, 0.50, 0.0), Vector3(0.95, 1.0, 2.8), mat_wood)
	for z_p: float in [-1.25, 1.25]:
		_add_visual_box(stall, "PostFront", Vector3(0.75, 1.25, z_p), Vector3(0.14, 2.5, 0.14), mat_wood)
		_add_visual_box(stall, "PostBack", Vector3(-0.75, 1.35, z_p), Vector3(0.14, 2.7, 0.14), mat_wood)

	for i: int in range(5):
		var mat_s: Material = mat_awning_a if i % 2 == 0 else mat_awning_b
		_add_visual_box(stall, "Stripe_%d" % i, Vector3(0.0, 2.55, -1.2 + float(i) * 0.6), Vector3(1.8, 0.10, 0.56), mat_s)

	var flask_red: StandardMaterial3D = MeshFactory.make_emissive_material(Color(0.95, 0.25, 0.32), 0.9)
	var flask_blue: StandardMaterial3D = MeshFactory.make_emissive_material(Color(0.28, 0.68, 0.98), 0.9)
	for i: int in range(4):
		var f_mat: Material = flask_red if i % 2 == 0 else (flask_blue if i == 1 else mat_glow)
		var flask: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_sphere(0.14, 6, 4), f_mat, "PotionFlask_%d" % i, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		flask.position = Vector3(0.45, 1.12, -0.75 + float(i) * 0.5)
		stall.add_child(flask)


static func _build_bank_pavilion(
	parent: Node3D,
	pos: Vector3,
	mat_stone: Material,
	mat_dark: Material,
	mat_wood: Material,
	mat_gold: Material,
	mat_azure: Material
) -> void:
	var bank: Node3D = Node3D.new()
	bank.name = "BankPavilion"
	bank.position = pos
	parent.add_child(bank)

	_add_static_box(bank, "BankVaultBack", Vector3(0.0, 1.7, -1.3), Vector3(5.2, 3.4, 1.6), mat_stone)
	_add_static_box(bank, "BankCounter", Vector3(0.0, 0.52, 1.1), Vector3(4.6, 1.04, 0.9), mat_wood)
	_add_visual_box(bank, "BankRoof", Vector3(0.0, 3.55, -0.4), Vector3(5.6, 0.45, 3.6), mat_dark)
	_add_visual_box(bank, "BankCrest", Vector3(0.0, 2.6, -0.42), Vector3(1.1, 0.8, 0.14), mat_gold)
	_add_visual_box(bank, "BankBanner", Vector3(1.9, 2.1, -0.44), Vector3(0.65, 1.2, 0.08), mat_azure)
	# Bank Vault Chest at (-1.3, 0.0, 1.3) -> world (-11.8, 0.0, -17.2)
	_add_static_box(bank, "BankVaultChest", Vector3(-1.3, 0.35, 1.3), Vector3(0.95, 0.70, 0.65), mat_gold)


static func _build_species_shop_pavilion(
	parent: Node3D,
	pos: Vector3,
	mat_wall: Material,
	mat_awning: Material,
	mat_wood: Material,
	mat_gold: Material,
	mat_glow: Material
) -> void:
	var shop: Node3D = Node3D.new()
	shop.name = "SpeciesChangingShop"
	shop.position = pos
	parent.add_child(shop)

	_add_static_box(shop, "ShopWall", Vector3(0.0, 1.5, -1.2), Vector3(4.6, 3.0, 1.4), mat_wall)
	_add_static_box(shop, "ShopCounter", Vector3(0.0, 0.5, 1.1), Vector3(4.0, 1.0, 0.85), mat_wood)
	_add_visual_box(shop, "ShopAwning", Vector3(0.0, 2.75, 0.2), Vector3(4.8, 0.22, 2.6), mat_awning)
	# Full-length ornate mirror at (1.3, 0, 1.3) -> world (7.8, 0, -17.2)
	_add_static_box(shop, "MirrorFrame", Vector3(1.3, 1.0, 1.3), Vector3(0.95, 1.9, 0.22), mat_gold)
	_add_visual_box(shop, "MirrorGlass", Vector3(1.3, 1.05, 1.42), Vector3(0.72, 1.55, 0.06), mat_glow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)


static func _build_crate_cluster(parent: Node3D, pos: Vector3, mat_wood: Material, mat_light: Material) -> void:
	var c: Node3D = Node3D.new()
	c.name = "CrateCluster"
	c.position = pos
	parent.add_child(c)
	_add_static_box(c, "CrateA", Vector3(0.0, 0.4, 0.0), Vector3(0.8, 0.8, 0.8), mat_wood)
	_add_static_box(c, "CrateB", Vector3(0.85, 0.32, 0.15), Vector3(0.64, 0.64, 0.64), mat_light)


static func _build_flower_box(parent: Node3D, pos: Vector3, mat_wood: Material, mat_leaf: Material) -> void:
	var fb: Node3D = Node3D.new()
	fb.name = "FlowerBox"
	fb.position = pos
	parent.add_child(fb)
	_add_static_box(fb, "Box", Vector3(0.0, 0.25, 0.0), Vector3(1.1, 0.5, 0.55), mat_wood)
	_add_visual_box(fb, "Greens", Vector3(0.0, 0.55, 0.0), Vector3(0.95, 0.24, 0.42), mat_leaf)


static func _build_adventurers_gate(
	parent: Node3D,
	mat_stone: Material,
	mat_dark: Material,
	mat_wood: Material,
	mat_crimson: Material,
	mat_gold: Material,
	mat_iron: Material,
	mat_glow: Material,
	lantern_lights: Array[OmniLight3D]
) -> void:
	_add_static_box(parent, "GateTowerWest", Vector3(-5.5, 2.0, 14.5), Vector3(2.2, 4.0, 2.4), mat_stone)
	_add_static_box(parent, "GateTowerEast", Vector3(5.5, 2.0, 14.5), Vector3(2.2, 4.0, 2.4), mat_stone)
	_add_visual_box(parent, "GateArchLintel", Vector3(0.0, 3.65, 14.5), Vector3(9.2, 0.85, 1.8), mat_dark)
	_add_visual_box(parent, "GateBattlement", Vector3(0.0, 4.25, 14.5), Vector3(12.2, 0.45, 2.0), mat_stone)
	_add_visual_box(parent, "GateSignBeam", Vector3(0.0, 3.35, 13.5), Vector3(3.4, 0.5, 0.16), mat_wood)
	_build_banner_post(parent, "GateBannerWest", Vector3(-4.2, 0.0, 13.2), mat_iron, mat_crimson, mat_gold)
	_build_banner_post(parent, "GateBannerEast", Vector3(4.2, 0.0, 13.2), mat_iron, mat_crimson, mat_gold)
	_build_iron_lantern(parent, "GateLanternWest", Vector3(-4.2, 0.0, 16.0), mat_iron, mat_glow, lantern_lights)
	_build_iron_lantern(parent, "GateLanternEast", Vector3(4.2, 0.0, 16.0), mat_iron, mat_glow, lantern_lights)


static func _build_hedge_row(parent: Node3D, center: Vector3, length_x: float, mat_leaf: Material) -> void:
	_add_visual_box(parent, "HedgeRow", center + Vector3(0.0, 0.55, 0.0), Vector3(length_x, 1.1, 1.1), mat_leaf)
