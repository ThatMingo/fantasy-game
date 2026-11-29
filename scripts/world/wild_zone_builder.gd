class_name WildZoneBuilder
extends RefCounted
## Builds the Guided-Open Sunlit Meadow Zone (Z = +20..+142, X = -52..+52) using
## Kenney 3D models (Mini Forest, Mini Dungeon, Mini Arena, Castle Kit,
## Fantasy Town Kit, Food Kit, Platformer Kit):
## 6 distinct Subzones (Caravan Camp, Whispering Orchard, Collapsed Statue,
## Mossy Hollow Cave, Riverside Camp, Briar Overlook), 2 Fast Travel wagons,
## hidden secrets, environmental hazards, and encounter markers.

const PACK_FOREST: String = "mini-forest"
const PACK_DUNGEON: String = "mini-dungeon"
const PACK_ARENA: String = "mini-arena"
const PACK_CASTLE: String = "castle"
const PACK_TOWN: String = "fantasy-town"
const PACK_FOOD: String = "food"
const PACK_PLATFORMER: String = "platformer"

static var _meadow_grass_mat: StandardMaterial3D = null


static func _make_meadow_grass_material() -> StandardMaterial3D:
	if _meadow_grass_mat != null:
		return _meadow_grass_mat
	var img: Image = Image.create(128, 128, false, Image.FORMAT_RGB8)
	var base: Color = Color(0.38, 0.65, 0.30)
	img.fill(base)
	for y: int in range(128):
		for x: int in range(128):
			var n: int = ((x * 73 + y * 139) ^ (x * 19 - y * 43)) & 31
			if n < 5:
				img.set_pixel(x, y, Color(0.34, 0.59, 0.27))
			elif n > 27:
				img.set_pixel(x, y, Color(0.43, 0.70, 0.33))
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.uv1_scale = Vector3(0.28, 0.28, 0.28)
	mat.uv1_triplanar = true
	mat.roughness = 0.88
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_meadow_grass_mat = mat
	return mat


static func build(parent: Node3D = null) -> Dictionary:
	var root: Node3D = Node3D.new()
	root.name = "SunlitMeadow"
	if parent != null:
		parent.add_child(root)

	var lantern_lights: Array[OmniLight3D] = []
	var campfire_lights: Array[OmniLight3D] = []
	var emissive_materials: Array[StandardMaterial3D] = []
	var npc_spawns: Array[Dictionary] = []
	var enemy_spawns: Array[Dictionary] = []
	var interactable_spawns: Array[Dictionary] = []
	var secret_markers: Array[Dictionary] = []
	var encounter_markers: Array[Dictionary] = []
	var hazard_markers: Array[Dictionary] = []
	var player_spawns: Array[Vector3] = [
		Vector3(-1.5, 0.2, 23.0),
		Vector3(1.5, 0.2, 23.0),
		Vector3(-2.5, 0.2, 24.5),
		Vector3(2.5, 0.2, 24.5),
	]

	var subzone_regions: Array[Dictionary] = [
		{
			"zone_id": Terms.ZoneId.SUNLIT_MEADOW,
			"subzone_id": Terms.SubzoneId.CARAVAN_CAMP,
			"name": Terms.subzone_name(Terms.SubzoneId.CARAVAN_CAMP),
			"min_pos": Vector3(-10.0, -1.0, 35.0),
			"max_pos": Vector3(10.0, 6.0, 49.0),
		},
		{
			"zone_id": Terms.ZoneId.SUNLIT_MEADOW,
			"subzone_id": Terms.SubzoneId.WHISPERING_ORCHARD,
			"name": Terms.subzone_name(Terms.SubzoneId.WHISPERING_ORCHARD),
			"min_pos": Vector3(16.0, -1.0, 45.0),
			"max_pos": Vector3(40.0, 8.0, 68.0),
		},
		{
			"zone_id": Terms.ZoneId.SUNLIT_MEADOW,
			"subzone_id": Terms.SubzoneId.COLLAPSED_STATUE,
			"name": Terms.subzone_name(Terms.SubzoneId.COLLAPSED_STATUE),
			"min_pos": Vector3(-38.0, -1.0, 54.0),
			"max_pos": Vector3(-14.0, 8.0, 74.0),
		},
		{
			"zone_id": Terms.ZoneId.SUNLIT_MEADOW,
			"subzone_id": Terms.SubzoneId.MOSSY_HOLLOW_CAVE,
			"name": Terms.subzone_name(Terms.SubzoneId.MOSSY_HOLLOW_CAVE),
			"min_pos": Vector3(19.0, -1.0, 71.0),
			"max_pos": Vector3(46.0, 10.0, 95.0),
		},
		{
			"zone_id": Terms.ZoneId.SUNLIT_MEADOW,
			"subzone_id": Terms.SubzoneId.RIVERSIDE_CAMP,
			"name": Terms.subzone_name(Terms.SubzoneId.RIVERSIDE_CAMP),
			"min_pos": Vector3(-32.0, -1.0, 86.0),
			"max_pos": Vector3(-14.8, 7.0, 108.0),
		},
		{
			"zone_id": Terms.ZoneId.SUNLIT_MEADOW,
			"subzone_id": Terms.SubzoneId.BRIAR_OVERLOOK,
			"name": Terms.subzone_name(Terms.SubzoneId.BRIAR_OVERLOOK),
			"min_pos": Vector3(-14.5, -1.0, 79.0),
			"max_pos": Vector3(14.5, 10.0, 126.0),
		},
	]

	# Meadow & biome materials
	var mat_grass: StandardMaterial3D = _make_meadow_grass_material()
	var mat_grass_deep: StandardMaterial3D = MeshFactory.make_foliage_material(Color(0.28, 0.54, 0.26))
	var mat_dirt_road: StandardMaterial3D = MeshFactory.make_matte_material(Color(0.68, 0.56, 0.40), 0.92)
	var mat_cobble_fade: StandardMaterial3D = MainZoneDistricts.make_stylized_cobble_material(Color(0.70, 0.64, 0.56), Color(0.50, 0.45, 0.39), 0.45, false)
	var mat_stone_moss: StandardMaterial3D = MeshFactory.make_stone_material(Color(0.48, 0.57, 0.44))
	var mat_cavern_rock: StandardMaterial3D = MeshFactory.make_stone_material(Color(0.36, 0.38, 0.40))
	var mat_wood_warm: StandardMaterial3D = MeshFactory.make_wood_material(Color(0.60, 0.42, 0.26))
	var mat_water: ShaderMaterial = MainZoneDistricts.make_canal_water_material()

	var mat_lantern_glow: StandardMaterial3D = MeshFactory.make_emissive_material(Color(1.0, 0.82, 0.44), 2.0)
	var mat_ember_glow: StandardMaterial3D = MeshFactory.make_emissive_material(Color(1.0, 0.48, 0.16), 2.4)
	var mat_rune_glow: StandardMaterial3D = MeshFactory.make_emissive_material(Color(0.62, 0.46, 0.96), 2.1)
	var mat_fungi_blue: StandardMaterial3D = MeshFactory.make_emissive_material(Color(0.32, 0.78, 0.98), 2.0)
	var mat_fungi_amber: StandardMaterial3D = MeshFactory.make_emissive_material(Color(0.98, 0.72, 0.26), 1.9)
	emissive_materials.append(mat_lantern_glow)
	emissive_materials.append(mat_rune_glow)
	emissive_materials.append(mat_fungi_blue)
	emissive_materials.append(mat_fungi_amber)

	# 1. Meadow Ground & Winding Road Network (Z = +20..+142, X = -52..+52)
	var terrain_group: Node3D = Node3D.new()
	terrain_group.name = "MeadowTerrain"
	root.add_child(terrain_group)

	_add_static_box(terrain_group, "MeadowFloor", Vector3(0.0, -0.35, 81.0), Vector3(104.0, 0.70, 122.0), mat_grass)

	# Seamless cobblestone-to-dirt road from Adventurers' Gate (Z=20) south through the meadow
	_add_visual_box(terrain_group, "RoadGateFade", Vector3(0.0, 0.015, 24.0), Vector3(5.6, 0.03, 8.0), mat_cobble_fade, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	_add_visual_box(terrain_group, "RoadNorth", Vector3(0.0, 0.012, 34.0), Vector3(5.2, 0.024, 14.0), mat_dirt_road, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	_add_visual_box(terrain_group, "RoadMid", Vector3(0.8, 0.012, 54.0), Vector3(4.6, 0.024, 16.0), mat_dirt_road, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	_add_visual_box(terrain_group, "RoadSouth", Vector3(0.4, 0.012, 68.5), Vector3(4.8, 0.024, 13.0), mat_dirt_road, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)

	# Branching side trails for Guided-Open exploration
	_add_visual_box(terrain_group, "StatueSideTrail", Vector3(-11.5, 0.014, 63.5), Vector3(21.0, 0.024, 3.0), mat_dirt_road, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	_add_visual_box(terrain_group, "OrchardSideTrail", Vector3(12.5, 0.014, 53.5), Vector3(22.0, 0.024, 2.8), mat_dirt_road, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	_add_visual_box(terrain_group, "CaveSideTrail", Vector3(14.0, 0.014, 75.5), Vector3(22.0, 0.024, 2.8), mat_dirt_road, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	_add_visual_box(terrain_group, "RiversideTrailNorth", Vector3(-11.0, 0.014, 78.0), Vector3(12.0, 0.024, 2.8), mat_dirt_road, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	_add_visual_box(terrain_group, "RiversideTrailSouth", Vector3(-16.5, 0.014, 86.5), Vector3(3.2, 0.024, 16.0), mat_dirt_road, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)

	# 2. Caravan Camp (SubzoneId.CARAVAN_CAMP, around (0, 0, 42))
	var camp_group: Node3D = Node3D.new()
	camp_group.name = "CaravanCamp"
	root.add_child(camp_group)
	_build_caravan_camp(camp_group, mat_dirt_road, mat_lantern_glow, mat_ember_glow, lantern_lights, campfire_lights)

	# 3. Babbling Brook (Z = +60) & Winding River Bend to Riverside Camp (Z = +92)
	var brook_group: Node3D = Node3D.new()
	brook_group.name = "SunlitRiverAndBrooks"
	root.add_child(brook_group)

	var brook_plane: PlaneMesh = PlaneMesh.new()
	brook_plane.size = Vector2(44.0, 2.8)
	brook_plane.subdivide_width = 24
	brook_plane.subdivide_depth = 4
	var brook_mi: MeshInstance3D = MeshFactory.make_mesh_instance(brook_plane, mat_water, "BrookWater", GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	brook_mi.position = Vector3(3.0, -0.10, 60.0)
	brook_group.add_child(brook_mi)
	_build_rock_bank_row(brook_group, "BrookStones", Vector3(3.0, 0.0, 58.4), 40.0, 10)
	_build_rock_bank_row(brook_group, "BrookStonesSouth", Vector3(3.0, 0.0, 61.6), 40.0, 10)
	_build_wooden_footbridge(brook_group, Vector3(1.2, 0.0, 60.0), mat_wood_warm)

	var river_plane: PlaneMesh = PlaneMesh.new()
	river_plane.size = Vector2(24.0, 3.2)
	river_plane.subdivide_width = 16
	river_plane.subdivide_depth = 4
	var river_mi: MeshInstance3D = MeshFactory.make_mesh_instance(river_plane, mat_water, "LowerRiverChannel", GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	river_mi.position = Vector3(-24.5, -0.10, 91.5)
	brook_group.add_child(river_mi)
	_build_rock_bank_row(brook_group, "RiverStonesN", Vector3(-24.5, 0.0, 89.7), 22.0, 6)
	_build_rock_bank_row(brook_group, "RiverStonesS", Vector3(-24.5, 0.0, 93.3), 22.0, 6)
	_build_wooden_footbridge(brook_group, Vector3(-16.5, 0.0, 91.5), mat_wood_warm)

	# 4. Whispering Orchard (SubzoneId.WHISPERING_ORCHARD, around (+26, 0, 56))
	var orchard_group: Node3D = Node3D.new()
	orchard_group.name = "WhisperingOrchard"
	root.add_child(orchard_group)
	_build_whispering_orchard(orchard_group, Vector3(26.0, 0.0, 56.0), mat_dirt_road, mat_rune_glow, lantern_lights)

	# 5. Collapsed Statue Glade (SubzoneId.COLLAPSED_STATUE, around (-24, 0, 64))
	var statue_group: Node3D = Node3D.new()
	statue_group.name = "CollapsedStatueGlade"
	root.add_child(statue_group)
	_build_collapsed_statue_glade(statue_group, Vector3(-24.5, 0.0, 62.5))
	_build_rune_pillar(statue_group, "AncientRuneStone", Vector3(-24.0, 0.0, 64.5), mat_rune_glow)

	# 6. Mossy Hollow Cave (SubzoneId.MOSSY_HOLLOW_CAVE, around (+30, 0, 82))
	var cave_group: Node3D = Node3D.new()
	cave_group.name = "MossyHollowCave"
	root.add_child(cave_group)
	_build_mossy_hollow_cave(cave_group, Vector3(30.0, 0.0, 82.0), mat_cavern_rock, mat_fungi_blue, mat_fungi_amber, lantern_lights)

	# 7. Riverside Camp (SubzoneId.RIVERSIDE_CAMP, around (-16, 0, 96))
	var riverside_group: Node3D = Node3D.new()
	riverside_group.name = "RiversideCamp"
	root.add_child(riverside_group)
	_build_riverside_camp(riverside_group, Vector3(-18.5, 0.0, 97.0), mat_dirt_road, mat_lantern_glow, mat_ember_glow, lantern_lights, campfire_lights)

	# 8. Briar Overlook Plateau & Scenic Overlook Terrace (SubzoneId.BRIAR_OVERLOOK, Z = +82..+126)
	var overlook_group: Node3D = Node3D.new()
	overlook_group.name = "BriarOverlook"
	root.add_child(overlook_group)
	_build_briar_overlook(overlook_group, mat_stone_moss, mat_rune_glow, mat_lantern_glow, lantern_lights)

	# 9. Natural Varied Trees, Rock Outcrops, Wildflowers & Rolling Hills
	var foliage_group: Node3D = Node3D.new()
	foliage_group.name = "MeadowFoliageAndHills"
	root.add_child(foliage_group)

	var tree_specs: Array[Dictionary] = [
		{"pos": Vector3(-13.5, 0.0, 27.0), "scale": 1.85, "kind": "high"},
		{"pos": Vector3(-16.2, 0.0, 31.5), "scale": 1.55, "kind": "town"},
		{"pos": Vector3(13.0, 0.0, 29.0), "scale": 1.75, "kind": "round"},
		{"pos": Vector3(16.5, 0.0, 34.0), "scale": 1.60, "kind": "forest"},
		{"pos": Vector3(-11.0, 0.0, 50.5), "scale": 1.95, "kind": "high"},
		{"pos": Vector3(-14.5, 0.0, 53.0), "scale": 1.50, "kind": "crooked"},
		{"pos": Vector3(11.5, 0.0, 50.0), "scale": 1.80, "kind": "round"},
		{"pos": Vector3(13.5, 0.0, 67.0), "scale": 1.55, "kind": "forest"},
		{"pos": Vector3(-9.5, 0.0, 72.5), "scale": 1.80, "kind": "high"},
		{"pos": Vector3(-31.0, 0.0, 56.0), "scale": 2.05, "kind": "high"},
		{"pos": Vector3(-28.0, 0.0, 54.5), "scale": 1.60, "kind": "town"},
		{"pos": Vector3(-17.0, 0.0, 56.5), "scale": 1.75, "kind": "round"},
		{"pos": Vector3(-32.0, 0.0, 69.5), "scale": 1.90, "kind": "crooked"},
		{"pos": Vector3(-18.0, 0.0, 71.5), "scale": 1.55, "kind": "forest"},
		{"pos": Vector3(-36.0, 0.0, 82.0), "scale": 2.15, "kind": "pine"},
		{"pos": Vector3(-39.5, 0.0, 108.0), "scale": 2.05, "kind": "high"},
		{"pos": Vector3(-26.0, 0.0, 118.0), "scale": 1.85, "kind": "round"},
		{"pos": Vector3(24.0, 0.0, 112.0), "scale": 1.95, "kind": "pine"},
		{"pos": Vector3(31.0, 0.0, 120.0), "scale": 2.15, "kind": "high"},
	]
	for i: int in range(tree_specs.size()):
		var spec: Dictionary = tree_specs[i]
		_build_meadow_tree(foliage_group, "MeadowTree_%d" % i, spec["pos"] as Vector3, float(spec["scale"]), str(spec["kind"]), float(i * 41))

	# Natural mossy mounds & hillocks using Kenney Mini Forest rocks/grass patches
	_build_meadow_mound(foliage_group, "MoundWest", Vector3(-18.5, 0.0, 42.0), 3.4, mat_grass_deep)
	_build_meadow_mound(foliage_group, "MoundEast", Vector3(17.0, 0.0, 38.0), 3.6, mat_grass_deep)
	_build_meadow_mound(foliage_group, "MoundOrchardNorth", Vector3(36.5, 0.0, 44.0), 4.0, mat_grass_deep)
	_build_meadow_mound(foliage_group, "MoundSouthWest", Vector3(-35.0, 0.0, 116.0), 4.4, mat_grass_deep)
	_build_meadow_mound(foliage_group, "MoundSouthEast", Vector3(34.0, 0.0, 118.0), 4.6, mat_grass_deep)

	var flower_spots: Array[Vector3] = [
		Vector3(-5.5, 0.0, 29.0), Vector3(6.2, 0.0, 31.5), Vector3(-6.8, 0.0, 53.0),
		Vector3(6.8, 0.0, 54.5), Vector3(-5.0, 0.0, 67.5), Vector3(7.5, 0.0, 69.0),
		Vector3(-19.5, 0.0, 65.5), Vector3(-28.5, 0.0, 62.0),
		Vector3(21.5, 0.0, 50.0), Vector3(32.5, 0.0, 61.5),
		Vector3(-22.5, 0.0, 102.0), Vector3(5.5, 1.4, 112.0),
	]
	for i: int in range(flower_spots.size()):
		_build_wildflower_patch(foliage_group, "Wildflowers_%d" % i, flower_spots[i], i)

	_build_rock_outcrop(foliage_group, "RockNorthWest", Vector3(-9.0, 0.0, 32.0), 1.8)
	_build_rock_outcrop(foliage_group, "RockBrookEast", Vector3(9.5, 0.0, 61.5), 2.1)
	_build_rock_outcrop(foliage_group, "RockGladeEntry", Vector3(-15.0, 0.0, 60.5), 1.9)
	_build_rock_outcrop(foliage_group, "RockRiverside", Vector3(-25.5, 0.0, 101.5), 2.2)

	# 10. Natural Geographic Boundaries (X = -52..+52, Z = +20..+142)
	var bounds_group: Node3D = Node3D.new()
	bounds_group.name = "MeadowBoundaries"
	root.add_child(bounds_group)

	_add_static_box(bounds_group, "RidgeWest", Vector3(-50.5, 1.8, 81.0), Vector3(3.0, 3.6, 122.0), mat_stone_moss, false)
	_add_static_box(bounds_group, "RidgeEast", Vector3(50.5, 1.8, 81.0), Vector3(3.0, 3.6, 122.0), mat_stone_moss, false)
	_add_static_box(bounds_group, "RidgeSouth", Vector3(0.0, 1.4, 140.8), Vector3(104.0, 2.8, 2.4), mat_stone_moss, false)
	_add_static_box(bounds_group, "NorthFlankWest", Vector3(-28.5, 1.3, 20.5), Vector3(46.0, 2.6, 2.0), mat_stone_moss, false)
	_add_static_box(bounds_group, "NorthFlankEast", Vector3(28.5, 1.3, 20.5), Vector3(46.0, 2.6, 2.0), mat_stone_moss, false)

	for i: int in range(14):
		var z_p: float = 24.0 + float(i) * 8.4
		_build_meadow_tree(bounds_group, "EdgeTreeW_%d" % i, Vector3(-47.0, 0.0, z_p), 2.1, "high" if i % 2 == 0 else "pine", float(i * 31))
		_build_meadow_tree(bounds_group, "EdgeTreeE_%d" % i, Vector3(46.5, 0.0, z_p), 2.0, "round" if i % 2 == 0 else "forest", float(i * 53))
		if i % 2 == 0:
			var r_w: Node3D = KenneyAssets.instantiate(PACK_CASTLE, "rocks-large", 3.6, float(i * 25), true)
			r_w.position = Vector3(-49.5, 0.0, z_p)
			bounds_group.add_child(r_w)
			var r_e: Node3D = KenneyAssets.instantiate(PACK_CASTLE, "rocks-large", 3.6, float(i * 40), true)
			r_e.position = Vector3(49.5, 0.0, z_p)
			bounds_group.add_child(r_e)

	# 11. NPCs across Subzones
	npc_spawns.append({
		"id": "traveling_merchant",
		"name": "Bram",
		"role": "Caravan Merchant",
		"species": Terms.SpeciesId.BADGER,
		"position": Vector3(-3.5, 0.0, 41.0),
		"facing_yaw": 0.4,
		"dialogue": "Rest by the fire! Potion refills are cheap here at Caravan Camp.",
		"has_full_dialogue": false,
		"subzone_id": Terms.SubzoneId.CARAVAN_CAMP,
	})
	npc_spawns.append({
		"id": "caravan_scout",
		"name": "Rowan",
		"role": "Guild Scout",
		"species": Terms.SpeciesId.FOX,
		"position": Vector3(2.2, 0.0, 44.5),
		"facing_yaw": -0.4,
		"dialogue": "The blight thickened near Collapsed Statue Glade. Investigate the ancient runes there before pushing to Briar Overlook!",
		"has_full_dialogue": true,
		"quest_id": "msq_1_road_to_meadow",
		"subzone_id": Terms.SubzoneId.CARAVAN_CAMP,
	})
	npc_spawns.append({
		"id": "orchard_keeper",
		"name": "Linden",
		"role": "Orchard Keeper",
		"species": Terms.SpeciesId.RABBIT,
		"position": Vector3(20.5, 0.0, 52.5),
		"facing_yaw": 0.6,
		"dialogue": "Bramble thorns and crackling crystals sprouted among the apple trees! Somewhere deeper in the orchard lies a lost Merchants' Guild crate.",
		"has_full_dialogue": true,
		"quest_id": "sq_lost_crate",
		"subzone_id": Terms.SubzoneId.WHISPERING_ORCHARD,
	})
	npc_spawns.append({
		"id": "riverside_scout",
		"name": "Sable",
		"role": "Riverside Scout",
		"species": Terms.SpeciesId.OWL,
		"position": Vector3(-15.5, 0.0, 95.0),
		"facing_yaw": -0.5,
		"dialogue": "You made it to Riverside Camp! Catch your breath by the river—Briar Overlook lies just east up the stone plateau.",
		"has_full_dialogue": true,
		"quest_id": "msq_2_briar_overlook",
		"subzone_id": Terms.SubzoneId.RIVERSIDE_CAMP,
	})

	# 12. Interactables (preserving exact Caravan Wagon & Statue Chest positions)
	interactable_spawns.append({
		"id": "meadow_caravan_camp",
		"type": "fast_travel_wagon",
		"position": Vector3(4.0, 0.0, 41.0),
		"subzone_id": Terms.SubzoneId.CARAVAN_CAMP,
		"metadata": {"fast_travel_id": "meadow_caravan_camp", "label": "Caravan Wagon"},
	})
	interactable_spawns.append({
		"id": "riverside_caravan_wagon",
		"type": "fast_travel_wagon",
		"position": Vector3(-17.5, 0.0, 96.5),
		"subzone_id": Terms.SubzoneId.RIVERSIDE_CAMP,
		"metadata": {"fast_travel_id": "riverside_camp", "label": "Riverside Caravan Wagon"},
	})
	interactable_spawns.append({
		"id": "statue_glade_chest",
		"type": "treasure_chest",
		"position": Vector3(-26.0, 0.0, 66.0),
		"subzone_id": Terms.SubzoneId.COLLAPSED_STATUE,
		"metadata": {"rarity": "rare", "label": "Ancient Chest"},
	})
	interactable_spawns.append({
		"id": "mossy_cave_chest",
		"type": "treasure_chest",
		"position": Vector3(32.5, 0.0, 84.5),
		"subzone_id": Terms.SubzoneId.MOSSY_HOLLOW_CAVE,
		"metadata": {"rarity": "rare", "recipe_id": "recipe_moss_warden_cloak", "label": "Mossy Relic Chest"},
	})
	interactable_spawns.append({
		"id": "ancient_rune_stone",
		"type": "quest_monument",
		"position": Vector3(-24.0, 0.0, 64.5),
		"subzone_id": Terms.SubzoneId.COLLAPSED_STATUE,
		"metadata": {"quest_id": "msq_1_road_to_meadow", "objective_id": "inspect_runes", "label": "Ancient Rune Stone"},
	})
	interactable_spawns.append({
		"id": "orchard_guild_crate",
		"type": "quest_object",
		"position": Vector3(28.0, 0.0, 58.0),
		"subzone_id": Terms.SubzoneId.WHISPERING_ORCHARD,
		"metadata": {"quest_id": "sq_lost_crate", "objective_id": "recover_crate", "label": "Merchants' Guild Cargo"},
	})
	interactable_spawns.append({
		"id": "mossy_ancient_carving",
		"type": "quest_object",
		"position": Vector3(31.0, 0.0, 81.5),
		"subzone_id": Terms.SubzoneId.MOSSY_HOLLOW_CAVE,
		"metadata": {"quest_id": "sq_mossy_relic", "objective_id": "retrieve_carving", "label": "Ancient Mossy Carving"},
	})
	interactable_spawns.append({
		"id": "overlook_decision_shrine",
		"type": "story_monument",
		"position": Vector3(0.0, 1.4, 102.0),
		"subzone_id": Terms.SubzoneId.BRIAR_OVERLOOK,
		"metadata": {"quest_id": "msq_2_briar_overlook", "vote_id": "briar_shrine_choice", "label": "Overlook Shrine"},
	})

	# 13. Hidden Secret Markers
	secret_markers.append({
		"id": "secret_orchard_herb_shrine",
		"name": "Sun-Kissed Apple Shrine",
		"zone_id": Terms.ZoneId.SUNLIT_MEADOW,
		"subzone_id": Terms.SubzoneId.WHISPERING_ORCHARD,
		"position": Vector3(31.5, 0.0, 52.0),
		"radius": 3.5,
		"reward": {"type": "recipe", "recipe_id": "recipe_sunlit_salve", "gold": 25, "xp": 20},
	})
	secret_markers.append({
		"id": "secret_statue_glade_alcove",
		"name": "Ancient Statue Alcove",
		"zone_id": Terms.ZoneId.SUNLIT_MEADOW,
		"subzone_id": Terms.SubzoneId.COLLAPSED_STATUE,
		"position": Vector3(-26.0, 0.0, 66.0),
		"radius": 3.5,
		"reward": {"type": "treasure", "gold": 35, "xp": 25},
	})
	secret_markers.append({
		"id": "secret_mossy_cave_recipe",
		"name": "Glowing Fungi Recipe Cache",
		"zone_id": Terms.ZoneId.SUNLIT_MEADOW,
		"subzone_id": Terms.SubzoneId.MOSSY_HOLLOW_CAVE,
		"position": Vector3(32.5, 0.0, 84.5),
		"radius": 4.0,
		"reward": {"type": "recipe", "recipe_id": "recipe_moss_warden_cloak", "gold": 40, "xp": 35},
	})
	secret_markers.append({
		"id": "secret_overlook_vista",
		"name": "Southern Meadow Vista",
		"zone_id": Terms.ZoneId.SUNLIT_MEADOW,
		"subzone_id": Terms.SubzoneId.BRIAR_OVERLOOK,
		"position": Vector3(0.0, 1.4, 118.0),
		"radius": 4.5,
		"reward": {"type": "exploration", "gold": 30, "xp": 30},
	})

	# 14. Environmental Hazard & Encounter Markers
	hazard_markers.append({
		"id": "orchard_bramble_patch",
		"hazard_type": "bramble_patch",
		"position": Vector3(23.5, 0.0, 55.0),
		"radius": 2.6,
		"zone_id": Terms.ZoneId.SUNLIT_MEADOW,
		"subzone_id": Terms.SubzoneId.WHISPERING_ORCHARD,
	})
	hazard_markers.append({
		"id": "orchard_arcane_crystal",
		"hazard_type": "arcane_crystal",
		"position": Vector3(29.0, 0.0, 59.5),
		"radius": 2.6,
		"zone_id": Terms.ZoneId.SUNLIT_MEADOW,
		"subzone_id": Terms.SubzoneId.WHISPERING_ORCHARD,
	})
	hazard_markers.append({
		"id": "overlook_briar_hazard",
		"hazard_type": "bramble_patch",
		"position": Vector3(-6.5, 1.4, 93.0),
		"radius": 2.4,
		"zone_id": Terms.ZoneId.SUNLIT_MEADOW,
		"subzone_id": Terms.SubzoneId.BRIAR_OVERLOOK,
	})

	encounter_markers.append({
		"id": "orchard_environmental_pack",
		"type": "environmental",
		"subzone_id": Terms.SubzoneId.WHISPERING_ORCHARD,
		"position": Vector3(26.5, 0.0, 57.0),
		"radius": 8.0,
	})
	encounter_markers.append({
		"id": "mossy_cave_ambush",
		"type": "reinforcement_wave",
		"wave_id": "mossy_cave_ambush",
		"subzone_id": Terms.SubzoneId.MOSSY_HOLLOW_CAVE,
		"position": Vector3(29.0, 0.0, 82.0),
		"trigger_radius": 7.0,
		"waves": [
			{"id": "cave_reinf_1", "enemy_type": "bramble_slime", "position": Vector3(27.5, 0.0, 84.5), "is_reinforcement": true},
			{"id": "cave_reinf_2", "enemy_type": "moss_archer", "position": Vector3(33.5, 0.0, 80.5), "is_reinforcement": true},
		],
	})
	encounter_markers.append({
		"id": "briar_overlook_boss",
		"type": "boss",
		"subzone_id": Terms.SubzoneId.BRIAR_OVERLOOK,
		"position": Vector3(0.0, 1.4, 90.0),
		"is_story_boss": true,
		"boss_id": "overlook_briar_warden",
	})

	# 15. Enemies (preserving the EXACT 3 Main Objective targets!)
	enemy_spawns.append({
		"id": "meadow_slime_1",
		"enemy_type": "bramble_slime",
		"position": Vector3(-3.2, 0.0, 52.5),
		"subzone_id": Terms.SubzoneId.NONE,
		"is_objective_target": false,
		"is_elite": false,
		"patrol_radius": 3.5,
	})
	enemy_spawns.append({
		"id": "meadow_slime_2",
		"enemy_type": "bramble_slime",
		"position": Vector3(4.5, 0.0, 54.0),
		"subzone_id": Terms.SubzoneId.NONE,
		"is_objective_target": false,
		"is_elite": false,
		"patrol_radius": 3.5,
	})
	enemy_spawns.append({
		"id": "meadow_ferret_1",
		"enemy_type": "bandit_ferret",
		"position": Vector3(-4.0, 0.0, 66.5),
		"subzone_id": Terms.SubzoneId.NONE,
		"is_objective_target": false,
		"is_elite": false,
		"patrol_radius": 4.0,
	})
	enemy_spawns.append({
		"id": "meadow_boar_1",
		"enemy_type": "thorn_boar",
		"position": Vector3(5.0, 0.0, 71.0),
		"subzone_id": Terms.SubzoneId.NONE,
		"is_objective_target": false,
		"is_elite": false,
		"patrol_radius": 4.0,
	})
	enemy_spawns.append({
		"id": "glade_guard_1",
		"enemy_type": "bandit_ferret",
		"position": Vector3(-20.5, 0.0, 61.0),
		"subzone_id": Terms.SubzoneId.COLLAPSED_STATUE,
		"is_objective_target": false,
		"is_elite": false,
		"patrol_radius": 3.0,
	})
	enemy_spawns.append({
		"id": "glade_guard_2",
		"enemy_type": "bramble_slime",
		"position": Vector3(-22.5, 0.0, 67.5),
		"subzone_id": Terms.SubzoneId.COLLAPSED_STATUE,
		"is_objective_target": false,
		"is_elite": false,
		"patrol_radius": 3.0,
	})
	enemy_spawns.append({
		"id": "orchard_archer_1",
		"enemy_type": "moss_archer",
		"position": Vector3(25.0, 0.0, 58.0),
		"subzone_id": Terms.SubzoneId.WHISPERING_ORCHARD,
		"is_objective_target": false,
		"is_elite": false,
		"patrol_radius": 3.5,
	})
	enemy_spawns.append({
		"id": "orchard_slime_1",
		"enemy_type": "bramble_slime",
		"position": Vector3(31.0, 0.0, 56.5),
		"subzone_id": Terms.SubzoneId.WHISPERING_ORCHARD,
		"is_objective_target": false,
		"is_elite": false,
		"patrol_radius": 3.0,
	})
	enemy_spawns.append({
		"id": "cave_badger_1",
		"enemy_type": "stone_badger",
		"position": Vector3(28.0, 0.0, 80.5),
		"subzone_id": Terms.SubzoneId.MOSSY_HOLLOW_CAVE,
		"is_objective_target": false,
		"is_elite": true,
		"patrol_radius": 2.5,
	})
	enemy_spawns.append({
		"id": "cave_ferret_1",
		"enemy_type": "bandit_ferret",
		"position": Vector3(33.0, 0.0, 83.0),
		"subzone_id": Terms.SubzoneId.MOSSY_HOLLOW_CAVE,
		"is_objective_target": false,
		"is_elite": false,
		"patrol_radius": 3.0,
	})
	enemy_spawns.append({
		"id": "overlook_boar_west",
		"enemy_type": "thorn_boar",
		"position": Vector3(-4.5, 1.4, 88.5),
		"subzone_id": Terms.SubzoneId.BRIAR_OVERLOOK,
		"is_objective_target": true,
		"is_elite": false,
		"patrol_radius": 3.5,
	})
	enemy_spawns.append({
		"id": "overlook_boar_east",
		"enemy_type": "thorn_boar",
		"position": Vector3(4.5, 1.4, 88.5),
		"subzone_id": Terms.SubzoneId.BRIAR_OVERLOOK,
		"is_objective_target": true,
		"is_elite": false,
		"patrol_radius": 3.5,
	})
	enemy_spawns.append({
		"id": "overlook_briar_warden",
		"enemy_type": "briar_warden",
		"position": Vector3(0.0, 1.4, 90.0),
		"subzone_id": Terms.SubzoneId.BRIAR_OVERLOOK,
		"is_objective_target": true,
		"is_elite": true,
		"is_story_boss": true,
		"patrol_radius": 2.5,
	})

	return {
		"root": root,
		"lantern_lights": lantern_lights,
		"campfire_lights": campfire_lights,
		"emissive_materials": emissive_materials,
		"npc_spawns": npc_spawns,
		"enemy_spawns": enemy_spawns,
		"interactable_spawns": interactable_spawns,
		"player_spawns": player_spawns,
		"subzone_regions": subzone_regions,
		"secret_markers": secret_markers,
		"encounter_markers": encounter_markers,
		"hazard_markers": hazard_markers,
	}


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


static func _build_camp_lantern(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	mat_glow: Material,
	lantern_lights: Array[OmniLight3D]
) -> void:
	MainZoneDistricts.build_iron_lantern(parent, node_name, pos, null, mat_glow, lantern_lights)


static func _build_campfire_ring(
	parent: Node3D,
	prefix: String,
	fire_pos: Vector3,
	mat_ember_glow: Material,
	campfire_lights: Array[OmniLight3D],
	energy: float
) -> void:
	var stones: Node3D = KenneyAssets.instantiate(PACK_FOREST, "stones", 1.8, 0.0, true)
	stones.name = prefix + "_Stones"
	stones.position = fire_pos
	parent.add_child(stones)

	var logs: Node3D = KenneyAssets.instantiate(PACK_CASTLE, "tree-log", 1.25, 35.0, true)
	logs.name = prefix + "_Logs"
	logs.position = fire_pos + Vector3(0.0, 0.05, 0.0)
	parent.add_child(logs)

	_add_visual_box(parent, prefix + "_Embers", fire_pos + Vector3(0.0, 0.16, 0.0), Vector3(0.55, 0.22, 0.55), mat_ember_glow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)

	var fire_light: OmniLight3D = OmniLight3D.new()
	fire_light.name = prefix + "_Light"
	fire_light.position = fire_pos + Vector3(0.0, 0.85, 0.0)
	fire_light.light_color = Color(1.0, 0.64, 0.28)
	fire_light.light_energy = energy
	fire_light.omni_range = 9.0
	fire_light.omni_attenuation = 1.3
	parent.add_child(fire_light)
	campfire_lights.append(fire_light)


static func _build_caravan_camp(
	parent: Node3D,
	mat_dirt: Material,
	mat_lantern_glow: Material,
	mat_ember_glow: Material,
	lantern_lights: Array[OmniLight3D],
	campfire_lights: Array[OmniLight3D]
) -> void:
	var pad: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_cylinder(7.8, 8.2, 0.03, 14), mat_dirt, "CampClearing", GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	pad.position = Vector3(0.0, 0.015, 42.0)
	parent.add_child(pad)

	var tent: Node3D = KenneyAssets.instantiate(PACK_FOREST, "tent", 2.5, 25.0, true)
	tent.name = "MerchantTent"
	tent.position = Vector3(-5.8, 0.0, 39.8)
	KenneyAssets.add_collision_box(tent)
	parent.add_child(tent)

	var barrel: Node3D = KenneyAssets.instantiate(PACK_DUNGEON, "barrel", 1.75, 0.0, true)
	barrel.position = Vector3(-4.2, 0.0, 42.6)
	KenneyAssets.add_collision_box(barrel)
	parent.add_child(barrel)

	var crate: Node3D = KenneyAssets.instantiate(PACK_PLATFORMER, "crate", 1.65, 15.0, true)
	crate.position = Vector3(-6.8, 0.0, 42.4)
	KenneyAssets.add_collision_box(crate)
	parent.add_child(crate)

	_build_campfire_ring(parent, "CaravanCampfire", Vector3(0.0, 0.0, 40.5), mat_ember_glow, campfire_lights, 1.65)

	var camp_lantern_locs: Array[Vector3] = [Vector3(-5.2, 0.0, 36.4), Vector3(5.8, 0.0, 37.0), Vector3(-6.8, 0.0, 44.8)]
	for idx: int in range(camp_lantern_locs.size()):
		_build_camp_lantern(parent, "CampLantern_%d" % idx, camp_lantern_locs[idx], mat_lantern_glow, lantern_lights)

	for side: float in [-1.0, 1.0]:
		var fx: float = side * 7.8
		_add_static_box(parent, "CampFence_%s" % ("W" if side < 0.0 else "E"), Vector3(fx, 0.45, 42.0), Vector3(0.28, 0.90, 8.5), null, false)
		for f_i: int in range(4):
			var fz: float = 38.8 + float(f_i) * 2.1
			var fence: Node3D = KenneyAssets.instantiate(PACK_FOREST, "fence", 2.1, 90.0, true)
			fence.position = Vector3(fx, 0.0, fz)
			parent.add_child(fence)

	var flag: Node3D = KenneyAssets.instantiate(PACK_FOREST, "flag", 2.2, 0.0, true)
	flag.position = Vector3(6.6, 0.0, 38.2)
	parent.add_child(flag)


static func _build_riverside_camp(
	parent: Node3D,
	center: Vector3,
	mat_dirt: Material,
	mat_lantern_glow: Material,
	mat_ember_glow: Material,
	lantern_lights: Array[OmniLight3D],
	campfire_lights: Array[OmniLight3D]
) -> void:
	var pad: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_cylinder(6.8, 7.2, 0.03, 14), mat_dirt, "RiversideClearing", GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	pad.position = center + Vector3(0.0, 0.015, 0.0)
	parent.add_child(pad)

	var tent: Node3D = KenneyAssets.instantiate(PACK_FOREST, "tent", 2.2, 35.0, true)
	tent.name = "RiversideScoutTent"
	tent.position = center + Vector3(-4.2, 0.0, -1.2)
	KenneyAssets.add_collision_box(tent)
	parent.add_child(tent)

	var crate: Node3D = KenneyAssets.instantiate(PACK_PLATFORMER, "crate-strong", 1.55, 18.0, true)
	crate.position = center + Vector3(-3.0, 0.0, 2.2)
	KenneyAssets.add_collision_box(crate)
	parent.add_child(crate)

	_build_campfire_ring(parent, "RiversideCampfire", center + Vector3(0.0, 0.0, 1.0), mat_ember_glow, campfire_lights, 1.55)
	_build_camp_lantern(parent, "RiversideLantern_0", center + Vector3(-2.5, 0.0, -3.5), mat_lantern_glow, lantern_lights)
	_build_camp_lantern(parent, "RiversideLantern_1", center + Vector3(3.2, 0.0, 2.8), mat_lantern_glow, lantern_lights)


static func _build_whispering_orchard(
	parent: Node3D,
	center: Vector3,
	mat_dirt: Material,
	mat_rune: Material,
	lantern_lights: Array[OmniLight3D]
) -> void:
	var clearing: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_cylinder(8.5, 9.0, 0.025, 16), mat_dirt, "OrchardClearing", GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	clearing.position = center + Vector3(0.0, 0.012, 0.0)
	parent.add_child(clearing)

	var apple_tree_offsets: Array[Vector3] = [
		Vector3(-5.5, 0.0, -6.0),
		Vector3(0.5, 0.0, -7.0),
		Vector3(6.8, 0.0, -4.5),
		Vector3(-6.2, 0.0, 4.5),
		Vector3(2.2, 0.0, 6.2),
		Vector3(7.5, 0.0, 4.0),
	]
	for i: int in range(apple_tree_offsets.size()):
		var t_pos: Vector3 = center + apple_tree_offsets[i]
		_build_meadow_tree(parent, "AppleTree_%d" % i, t_pos, 1.85, "round", float(i * 45))
		for a_idx: int in range(3):
			var ang: float = float(a_idx) * 2.1 + float(i)
			var apple: Node3D = KenneyAssets.instantiate(PACK_FOOD, "apple", 1.35, 0.0, false)
			apple.position = t_pos + Vector3(cos(ang) * 0.48, 2.65 + float(a_idx % 2) * 0.45, sin(ang) * 0.48)
			parent.add_child(apple)
		if i < 2:
			var crate: Node3D = KenneyAssets.instantiate(PACK_PLATFORMER, "crate", 1.25, float(i * 25), true)
			crate.position = t_pos + Vector3(0.95, 0.0, 0.55)
			parent.add_child(crate)
			var ground_apple: Node3D = KenneyAssets.instantiate(PACK_FOOD, "apple", 1.4, 0.0, false)
			ground_apple.position = t_pos + Vector3(0.95, 0.62, 0.55)
			parent.add_child(ground_apple)

	# Stone Orchard Shrine at (+27.5, 0, 53.5)
	_build_rune_pillar(parent, "OrchardShrine", Vector3(27.5, 0.0, 53.5), mat_rune)

	var shrine_light: OmniLight3D = OmniLight3D.new()
	shrine_light.name = "OrchardShrineLight"
	shrine_light.position = Vector3(27.5, 2.4, 53.5)
	shrine_light.light_color = Color(0.84, 0.72, 1.0)
	shrine_light.light_energy = 1.15
	shrine_light.omni_range = 7.5
	parent.add_child(shrine_light)
	lantern_lights.append(shrine_light)


static func _build_mossy_hollow_cave(
	parent: Node3D,
	center: Vector3,
	mat_rock: Material,
	mat_fungi_blue: Material,
	mat_fungi_amber: Material,
	lantern_lights: Array[OmniLight3D]
) -> void:
	# Rock cavern floor pad & mossy cavern walls positioned on -X and -Z so +X/+Z camera sees inside clearly
	_add_static_box(parent, "CaveStoneFloor", center + Vector3(1.0, 0.02, 0.5), Vector3(14.0, 0.08, 12.0), mat_rock)
	_add_static_box(parent, "CaveBackWall", center + Vector3(0.0, 2.0, -5.5), Vector3(14.0, 4.0, 2.2), mat_rock, false)
	_add_static_box(parent, "CaveWestWall", center + Vector3(-6.2, 1.8, -0.5), Vector3(2.2, 3.6, 11.0), mat_rock, false)

	for bx: float in [-4.5, -1.5, 1.5, 4.5]:
		var back_rock: Node3D = KenneyAssets.instantiate(PACK_CASTLE, "rocks-large", 3.6, bx * 18.0, true)
		back_rock.position = center + Vector3(bx, 0.0, -5.2)
		KenneyAssets.tint_materials(back_rock, Color(0.40, 0.45, 0.42), 0.45)
		parent.add_child(back_rock)

	for wz: float in [-3.5, 0.0, 3.0]:
		var west_rock: Node3D = KenneyAssets.instantiate(PACK_FOREST, "rocks-high", 3.2, wz * 25.0, true)
		west_rock.position = center + Vector3(-5.8, 0.0, wz)
		KenneyAssets.tint_materials(west_rock, Color(0.42, 0.48, 0.42), 0.45)
		parent.add_child(west_rock)

	# Natural mossy boulder cave entrance pillars (open wide so camera sees inside clearly)
	var arch_l: Node3D = KenneyAssets.instantiate(PACK_CASTLE, "rocks-large", 3.1, 20.0, true)
	arch_l.position = center + Vector3(-4.2, 0.0, 4.4)
	KenneyAssets.tint_materials(arch_l, Color(0.42, 0.48, 0.42), 0.45)
	parent.add_child(arch_l)
	var arch_r: Node3D = KenneyAssets.instantiate(PACK_FOREST, "rocks-high", 2.8, -35.0, true)
	arch_r.position = center + Vector3(5.6, 0.0, 4.4)
	KenneyAssets.tint_materials(arch_r, Color(0.40, 0.45, 0.42), 0.45)
	parent.add_child(arch_r)
	for sx: float in [-4.5, -1.5, 1.5, 4.5]:
		var edge_stone: Node3D = KenneyAssets.instantiate(PACK_FOREST, "stones", 1.8, sx * 25.0, true)
		edge_stone.position = center + Vector3(sx, 0.0, 6.2)
		parent.add_child(edge_stone)
	_add_static_box(parent, "CaveArchPillarL", center + Vector3(-4.2, 1.6, 4.5), Vector3(1.8, 3.2, 1.8), mat_rock, false)
	_add_static_box(parent, "CaveArchPillarR", center + Vector3(5.8, 1.6, 4.5), Vector3(1.8, 3.2, 1.8), mat_rock, false)

	var fungi_spots: Array[Vector3] = [
		center + Vector3(-4.2, 0.0, -2.5),
		center + Vector3(4.5, 0.0, -3.0),
		center + Vector3(-3.0, 0.0, 2.8),
		center + Vector3(3.8, 0.0, 3.0),
	]
	for i: int in range(fungi_spots.size()):
		var f_mat: Material = mat_fungi_blue if (i % 2 == 0) else mat_fungi_amber
		var mush: Node3D = KenneyAssets.instantiate(PACK_PLATFORMER, "mushrooms", 1.9, float(i * 65), true)
		mush.position = fungi_spots[i]
		parent.add_child(mush)

		var cap: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_sphere(0.28, 7, 4), f_mat, "GlowingFungi_%d" % i, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		cap.position = fungi_spots[i] + Vector3(0.0, 0.42, 0.0)
		cap.scale = Vector3(1.0, 0.55, 1.0)
		parent.add_child(cap)

		var f_light: OmniLight3D = OmniLight3D.new()
		f_light.name = "CaveFungiLight_%d" % i
		f_light.position = fungi_spots[i] + Vector3(0.0, 0.55, 0.0)
		f_light.light_color = Color(0.38, 0.80, 1.0) if (i % 2 == 0) else Color(1.0, 0.76, 0.34)
		f_light.light_energy = 1.25
		f_light.omni_range = 7.0
		parent.add_child(f_light)
		lantern_lights.append(f_light)


static func _build_wooden_footbridge(parent: Node3D, center: Vector3, mat_plank: Material) -> void:
	var bridge: Node3D = Node3D.new()
	bridge.name = "WoodenFootbridge"
	bridge.position = center
	parent.add_child(bridge)

	# Smooth invisible walkable ramp/deck collision so players cross effortlessly
	var north_ramp: StaticBody3D = StaticBody3D.new()
	north_ramp.position = Vector3(0.0, 0.04, -1.35)
	north_ramp.rotation.x = -0.20
	north_ramp.collision_layer = Terms.LAYER_WORLD
	north_ramp.collision_mask = 0
	bridge.add_child(north_ramp)
	var ns: BoxShape3D = BoxShape3D.new()
	ns.size = Vector3(3.4, 0.24, 1.9)
	var nc: CollisionShape3D = CollisionShape3D.new()
	nc.shape = ns
	north_ramp.add_child(nc)

	_add_static_box(bridge, "FootbridgeDeck", Vector3(0.0, 0.22, 0.0), Vector3(3.4, 0.24, 1.6), mat_plank, false)

	var south_ramp: StaticBody3D = StaticBody3D.new()
	south_ramp.position = Vector3(0.0, 0.04, 1.35)
	south_ramp.rotation.x = 0.20
	south_ramp.collision_layer = Terms.LAYER_WORLD
	south_ramp.collision_mask = 0
	bridge.add_child(south_ramp)
	var ss: BoxShape3D = BoxShape3D.new()
	ss.size = Vector3(3.4, 0.24, 1.9)
	var sc: CollisionShape3D = CollisionShape3D.new()
	sc.shape = ss
	south_ramp.add_child(sc)

	var model: Node3D = KenneyAssets.instantiate(PACK_FOREST, "bridge", 3.8, 90.0, true)
	model.name = "KenneyFootbridge"
	model.position = Vector3(0.0, -0.08, 0.0)
	bridge.add_child(model)


static func _build_meadow_tree(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	tree_scale: float,
	kind: String,
	rot_deg: float
) -> void:
	var tree: Node3D = Node3D.new()
	tree.name = node_name
	tree.position = pos
	parent.add_child(tree)

	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = Terms.LAYER_WORLD
	body.collision_mask = 0
	tree.add_child(body)

	var col_shape: CylinderShape3D = CylinderShape3D.new()
	col_shape.radius = 0.38 * (tree_scale / 1.65)
	col_shape.height = 2.2
	var col: CollisionShape3D = CollisionShape3D.new()
	col.shape = col_shape
	col.position = Vector3(0.0, 1.1, 0.0)
	body.add_child(col)

	var pack: String = PACK_FOREST
	var file: String = "tree"
	match kind:
		"high":
			pack = PACK_FOREST
			file = "tree-high"
		"town":
			pack = PACK_TOWN
			file = "tree"
		"round":
			pack = PACK_TOWN
			file = "tree-high-round"
		"crooked":
			pack = PACK_TOWN
			file = "tree-crooked"
		"pine":
			pack = PACK_PLATFORMER
			file = "tree-pine"
		_:
			pack = PACK_FOREST
			file = "tree"

	var vis: Node3D = KenneyAssets.instantiate(pack, file, tree_scale, rot_deg, true)
	vis.name = "KenneyTree"
	tree.add_child(vis)


static func _build_meadow_mound(parent: Node3D, node_name: String, pos: Vector3, mound_scale: float, _mat: Material) -> void:
	var mound: Node3D = KenneyAssets.instantiate(PACK_FOREST, "patch-grass", mound_scale, pos.x * 13.0, true)
	mound.name = node_name
	mound.position = pos
	parent.add_child(mound)


static func _build_wildflower_patch(parent: Node3D, node_name: String, pos: Vector3, idx: int) -> void:
	var patch: Node3D = Node3D.new()
	patch.name = node_name
	patch.position = pos
	parent.add_child(patch)

	var fl_a: Node3D = KenneyAssets.instantiate(PACK_PLATFORMER, "flowers" if idx % 2 == 0 else "flowers-tall", 1.35, float(idx * 35), true, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	patch.add_child(fl_a)
	var fl_b: Node3D = KenneyAssets.instantiate(PACK_PLATFORMER, "grass", 1.25, float(idx * 70), true, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	fl_b.position = Vector3(0.65, 0.0, -0.35)
	patch.add_child(fl_b)


static func _build_rock_outcrop(parent: Node3D, node_name: String, pos: Vector3, rock_scale: float) -> void:
	var rock: Node3D = KenneyAssets.instantiate(PACK_FOREST, "rocks-low", rock_scale, pos.x * 17.0, true)
	rock.name = node_name
	rock.position = pos
	KenneyAssets.add_collision_box(rock)
	parent.add_child(rock)


static func _build_rock_bank_row(parent: Node3D, node_name: String, center: Vector3, length_x: float, count: int) -> void:
	var group: Node3D = Node3D.new()
	group.name = node_name
	group.position = center
	parent.add_child(group)
	var step: float = length_x / float(maxi(1, count))
	for i: int in range(count):
		var rx: float = -length_x * 0.5 + step * (float(i) + 0.5)
		var st: Node3D = KenneyAssets.instantiate(PACK_FOREST, "stones" if i % 2 == 0 else "rocks-low", 1.4, float(i * 55), true)
		st.position = Vector3(rx, 0.0, 0.0)
		group.add_child(st)


static func _build_rune_pillar(parent: Node3D, node_name: String, pos: Vector3, mat_rune: Material) -> void:
	var p: Node3D = Node3D.new()
	p.name = node_name
	p.position = pos
	parent.add_child(p)
	var pillar: Node3D = KenneyAssets.instantiate(PACK_ARENA, "column", 1.38, 0.0, true)
	KenneyAssets.add_collision_box(pillar)
	p.add_child(pillar)
	_add_visual_box(p, "RuneBand", Vector3(0.0, 1.18, 0.0), Vector3(0.46, 0.22, 0.46), mat_rune, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)


static func _build_collapsed_statue_glade(parent: Node3D, center: Vector3) -> void:
	# Monumental fallen guardian statue resting on mossy boulders & broken temple columns
	var plinth: Node3D = KenneyAssets.instantiate(PACK_CASTLE, "rocks-large", 3.6, 18.0, true)
	plinth.name = "StatuePlinthRocks"
	plinth.position = center + Vector3(-1.0, 0.0, -1.5)
	KenneyAssets.tint_materials(plinth, Color(0.48, 0.58, 0.44), 0.45)
	KenneyAssets.add_collision_box(plinth)
	parent.add_child(plinth)

	var statue: Node3D = KenneyAssets.instantiate(PACK_ARENA, "statue", 3.6, 28.0, false)
	statue.name = "CollapsedGuardianStatue"
	statue.position = center + Vector3(-0.2, 0.95, 0.2)
	statue.rotation_degrees = Vector3(68.0, -35.0, 22.0)
	KenneyAssets.tint_materials(statue, Color(0.58, 0.62, 0.54), 0.35)
	KenneyAssets.add_collision_box(statue)
	parent.add_child(statue)

	var col_a: Node3D = KenneyAssets.instantiate(PACK_ARENA, "column-damaged", 2.2, 0.0, false)
	col_a.name = "BrokenPillarA"
	col_a.position = center + Vector3(2.8, 0.55, -1.6)
	col_a.rotation = Vector3(0.12, 0.65, PI * 0.46)
	KenneyAssets.add_collision_box(col_a)
	parent.add_child(col_a)

	var col_b: Node3D = KenneyAssets.instantiate(PACK_DUNGEON, "column", 1.9, 15.0, true)
	col_b.name = "StandingRuinsColumn"
	col_b.position = center + Vector3(-3.2, 0.0, 1.4)
	KenneyAssets.add_collision_box(col_b)
	parent.add_child(col_b)

	for i: int in range(5):
		var fern: Node3D = KenneyAssets.instantiate(PACK_PLATFORMER, "plant" if i % 2 == 0 else "flowers", 1.35, float(i * 42), true, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		fern.position = center + Vector3(-2.5 + float(i) * 1.3, 0.0, 2.2 - float(i % 2) * 3.8)
		parent.add_child(fern)


static func _build_briar_overlook(
	parent: Node3D,
	mat_moss: Material,
	mat_rune: Material,
	mat_lantern_glow: Material,
	lantern_lights: Array[OmniLight3D]
) -> void:
	# Walkable ramp from Y=0 (Z=74) up to Overlook Plateau Y=1.4 (Z=81)
	var ramp: StaticBody3D = StaticBody3D.new()
	ramp.name = "OverlookApproachRamp"
	ramp.position = Vector3(0.0, 0.48, 77.5)
	ramp.rotation.x = -0.197
	ramp.collision_layer = Terms.LAYER_WORLD
	ramp.collision_mask = 0
	parent.add_child(ramp)
	var r_shape: BoxShape3D = BoxShape3D.new()
	r_shape.size = Vector3(14.0, 0.50, 7.6)
	var r_col: CollisionShape3D = CollisionShape3D.new()
	r_col.shape = r_shape
	ramp.add_child(r_col)
	ramp.add_child(MeshFactory.make_mesh_instance(MeshFactory.create_box(r_shape.size), mat_moss, "RampMesh"))

	# Elevated plateau: X=-14..+14, Z=+81..+126, top surface at Y = 1.4
	_add_static_box(parent, "OverlookPlateau", Vector3(0.0, 0.20, 103.5), Vector3(28.0, 2.40, 45.0), mat_moss)

	# Dry carved stone Sanctuary dais (flat, walkable, zero water basin!)
	var mat_dais: StandardMaterial3D = MeshFactory.make_stone_material(Color(0.68, 0.66, 0.60))
	var mat_dais_inner: StandardMaterial3D = MeshFactory.make_stone_material(Color(0.58, 0.56, 0.52))
	var ring_outer: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_cylinder(6.4, 6.6, 0.08, 24), mat_dais, "SanctuaryCircle", GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	ring_outer.position = Vector3(0.0, 1.43, 90.0)
	parent.add_child(ring_outer)
	var ring_inner: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_cylinder(4.8, 4.8, 0.10, 20), mat_dais_inner, "SanctuaryInnerRing", GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	ring_inner.position = Vector3(0.0, 1.44, 90.0)
	parent.add_child(ring_inner)

	# Dramatic Briar Sanctuary Archway on NW flank
	var briar_arch: Node3D = KenneyAssets.instantiate(PACK_CASTLE, "wall-doorway", 3.2, 38.0, true)
	briar_arch.name = "BriarSanctuaryArch"
	briar_arch.position = Vector3(-9.8, 1.4, 84.0)
	KenneyAssets.tint_materials(briar_arch, Color(0.28, 0.18, 0.26), 0.65)
	KenneyAssets.add_collision_box(briar_arch)
	parent.add_child(briar_arch)

	for i: int in range(6):
		var angle: float = float(i) * (TAU / 6.0)
		var r_pos: Vector3 = Vector3(cos(angle) * 7.2, 1.4, 90.0 + sin(angle) * 6.2)
		_build_rune_pillar(parent, "RunePillar_%d" % i, r_pos, mat_rune)

	# Post-boss Story Decision Shrine at (0, 1.4, 102)
	var shrine_base: Node3D = KenneyAssets.instantiate(PACK_ARENA, "column", 1.55, 0.0, true)
	shrine_base.name = "DecisionShrineBase"
	shrine_base.position = Vector3(0.0, 1.4, 102.0)
	KenneyAssets.add_collision_box(shrine_base)
	parent.add_child(shrine_base)
	var shrine_trophy: Node3D = KenneyAssets.instantiate(PACK_ARENA, "trophy", 1.35, 0.0, false)
	shrine_trophy.position = Vector3(0.0, 2.95, 102.0)
	parent.add_child(shrine_trophy)
	_add_visual_box(parent, "DecisionShrineRune", Vector3(0.0, 2.75, 102.0), Vector3(0.75, 0.24, 0.75), mat_rune, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)

	# Dry scenic stone vista terrace at Z = 118
	var vista: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_cylinder(3.8, 4.0, 0.08, 18), mat_dais, "ScenicVistaPad", GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	vista.position = Vector3(0.0, 1.43, 118.0)
	parent.add_child(vista)

	var bench: Node3D = KenneyAssets.instantiate(PACK_TOWN, "stall-bench", 2.1, 90.0, true)
	bench.position = Vector3(2.2, 1.4, 118.5)
	parent.add_child(bench)

	_build_camp_lantern(parent, "VistaLantern", Vector3(-3.2, 1.4, 118.0), mat_lantern_glow, lantern_lights)

	var twilight_light: OmniLight3D = OmniLight3D.new()
	twilight_light.name = "SanctuaryTwilightGlow"
	twilight_light.position = Vector3(0.0, 3.2, 87.5)
	twilight_light.light_color = Color(0.74, 0.56, 1.0)
	twilight_light.light_energy = 1.35
	twilight_light.omni_range = 12.0
	parent.add_child(twilight_light)
	lantern_lights.append(twilight_light)
