class_name WildZoneBuilder
extends RefCounted
## Builds the Guided-Open Sunlit Meadow Zone (Z = +20..+102, X = -40..+40):
## Caravan Camp Fast Travel Point, winding trail & babbling brook footbridge,
## optional Collapsed Statue Glade, and Briar Overlook Main Objective arena.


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
	var player_spawns: Array[Vector3] = [
		Vector3(-1.5, 0.2, 23.0),
		Vector3(1.5, 0.2, 23.0),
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
			"subzone_id": Terms.SubzoneId.COLLAPSED_STATUE,
			"name": Terms.subzone_name(Terms.SubzoneId.COLLAPSED_STATUE),
			"min_pos": Vector3(-36.0, -1.0, 54.0),
			"max_pos": Vector3(-14.0, 8.0, 74.0),
		},
		{
			"zone_id": Terms.ZoneId.SUNLIT_MEADOW,
			"subzone_id": Terms.SubzoneId.BRIAR_OVERLOOK,
			"name": Terms.subzone_name(Terms.SubzoneId.BRIAR_OVERLOOK),
			"min_pos": Vector3(-15.0, -1.0, 79.0),
			"max_pos": Vector3(15.0, 8.0, 100.0),
		},
	]

	# Lush meadow palette
	var mat_grass: StandardMaterial3D = MeshFactory.make_foliage_material(Color(0.38, 0.64, 0.30))
	var mat_grass_deep: StandardMaterial3D = MeshFactory.make_foliage_material(Color(0.28, 0.54, 0.26))
	var mat_dirt_road: StandardMaterial3D = MeshFactory.make_matte_material(Color(0.68, 0.56, 0.40), 0.92)
	var mat_cobble_fade: StandardMaterial3D = MeshFactory.make_stone_material(Color(0.66, 0.62, 0.55))
	var mat_stone: StandardMaterial3D = MeshFactory.make_stone_material(Color(0.68, 0.67, 0.62))
	var mat_stone_moss: StandardMaterial3D = MeshFactory.make_stone_material(Color(0.50, 0.58, 0.46))
	var mat_wood: StandardMaterial3D = MeshFactory.make_wood_material(Color(0.48, 0.32, 0.20))
	var mat_wood_warm: StandardMaterial3D = MeshFactory.make_wood_material(Color(0.60, 0.42, 0.26))
	var mat_canvas: StandardMaterial3D = MeshFactory.make_matte_material(Color(0.93, 0.86, 0.72), 0.88)
	var mat_canopy_a: StandardMaterial3D = MeshFactory.make_foliage_material(Color(0.28, 0.56, 0.25))
	var mat_canopy_b: StandardMaterial3D = MeshFactory.make_foliage_material(Color(0.40, 0.66, 0.28))
	var mat_canopy_c: StandardMaterial3D = MeshFactory.make_foliage_material(Color(0.48, 0.64, 0.24))
	var mat_briar: StandardMaterial3D = MeshFactory.make_matte_material(Color(0.26, 0.18, 0.24), 0.90)
	var mat_water: StandardMaterial3D = MeshFactory.make_water_material(Color(0.20, 0.58, 0.72, 0.82))
	var mat_iron: StandardMaterial3D = MeshFactory.make_matte_material(Color(0.22, 0.22, 0.25), 0.55, 0.40)

	var mat_lantern_glow: StandardMaterial3D = MeshFactory.make_emissive_material(Color(1.0, 0.82, 0.44), 2.0)
	var mat_ember_glow: StandardMaterial3D = MeshFactory.make_emissive_material(Color(1.0, 0.48, 0.16), 2.4)
	var mat_rune_glow: StandardMaterial3D = MeshFactory.make_emissive_material(Color(0.62, 0.46, 0.96), 2.1)
	emissive_materials.append(mat_lantern_glow)
	emissive_materials.append(mat_rune_glow)

	# 1. Meadow Ground & Winding Road (Z = +20..+102, X = -40..+40)
	var terrain_group: Node3D = Node3D.new()
	terrain_group.name = "MeadowTerrain"
	root.add_child(terrain_group)

	_add_static_box(terrain_group, "MeadowFloor", Vector3(0.0, -0.35, 61.0), Vector3(80.0, 0.70, 82.0), mat_grass)

	# Seamless cobblestone-to-dirt road from Adventurers' Gate (Z=20) to Caravan Camp (Z=42) to Overlook (Z=76)
	_add_visual_box(terrain_group, "RoadGateFade", Vector3(0.0, 0.015, 24.0), Vector3(5.6, 0.03, 8.0), mat_cobble_fade, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	_add_visual_box(terrain_group, "RoadNorth", Vector3(0.0, 0.012, 34.0), Vector3(5.2, 0.024, 14.0), mat_dirt_road, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	_add_visual_box(terrain_group, "RoadMid", Vector3(0.8, 0.012, 54.0), Vector3(4.6, 0.024, 16.0), mat_dirt_road, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	_add_visual_box(terrain_group, "RoadSouth", Vector3(0.4, 0.012, 68.5), Vector3(4.8, 0.024, 13.0), mat_dirt_road, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	# Side trail branching west toward Collapsed Statue Glade (-24, 0, 64)
	_add_visual_box(terrain_group, "StatueSideTrail", Vector3(-11.5, 0.014, 63.5), Vector3(21.0, 0.024, 3.0), mat_dirt_road, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)

	# 2. Caravan Camp (SubzoneId.CARAVAN_CAMP, centered at (0, 0, 42))
	var camp_group: Node3D = Node3D.new()
	camp_group.name = "CaravanCamp"
	root.add_child(camp_group)

	_build_caravan_camp(camp_group, mat_dirt_road, mat_canvas, mat_wood, mat_stone, mat_iron, mat_lantern_glow, mat_ember_glow, lantern_lights, campfire_lights)

	# 3. Babbling Brook (Z = +60) & Wooden Footbridge
	var brook_group: Node3D = Node3D.new()
	brook_group.name = "BabblingBrook"
	root.add_child(brook_group)

	_add_visual_box(brook_group, "BrookWater", Vector3(3.0, -0.18, 60.0), Vector3(40.0, 0.12, 2.8), mat_water, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	_add_visual_box(brook_group, "BrookBankNorth", Vector3(3.0, -0.04, 58.5), Vector3(40.0, 0.16, 0.6), mat_stone_moss, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	_add_visual_box(brook_group, "BrookBankSouth", Vector3(3.0, -0.04, 61.5), Vector3(40.0, 0.16, 0.6), mat_stone_moss, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	_build_wooden_footbridge(brook_group, Vector3(1.2, 0.0, 60.0), mat_wood, mat_wood_warm)

	# 4. Clustered Stylized Trees, Meadow Mounds, Wildflowers & Rocks (avoiding uniform grid!)
	var foliage_group: Node3D = Node3D.new()
	foliage_group.name = "MeadowFoliageAndRocks"
	root.add_child(foliage_group)

	var tree_specs: Array[Dictionary] = [
		{"pos": Vector3(-13.5, 0.0, 27.0), "scale": 1.15, "tint": mat_canopy_a},
		{"pos": Vector3(-16.2, 0.0, 31.5), "scale": 0.95, "tint": mat_canopy_b},
		{"pos": Vector3(13.0, 0.0, 29.0), "scale": 1.05, "tint": mat_canopy_c},
		{"pos": Vector3(16.5, 0.0, 34.0), "scale": 0.90, "tint": mat_canopy_a},
		{"pos": Vector3(-11.0, 0.0, 50.5), "scale": 1.20, "tint": mat_canopy_b},
		{"pos": Vector3(-14.5, 0.0, 53.0), "scale": 0.95, "tint": mat_canopy_a},
		{"pos": Vector3(11.5, 0.0, 52.0), "scale": 1.10, "tint": mat_canopy_c},
		{"pos": Vector3(16.0, 0.0, 56.5), "scale": 1.25, "tint": mat_canopy_a},
		{"pos": Vector3(13.5, 0.0, 67.0), "scale": 0.92, "tint": mat_canopy_b},
		{"pos": Vector3(-9.5, 0.0, 72.5), "scale": 1.12, "tint": mat_canopy_c},
		# Trees framing Collapsed Statue Glade
		{"pos": Vector3(-31.0, 0.0, 56.0), "scale": 1.25, "tint": mat_canopy_a},
		{"pos": Vector3(-28.0, 0.0, 54.5), "scale": 0.95, "tint": mat_canopy_b},
		{"pos": Vector3(-17.0, 0.0, 56.5), "scale": 1.10, "tint": mat_canopy_a},
		{"pos": Vector3(-32.0, 0.0, 69.5), "scale": 1.18, "tint": mat_canopy_c},
		{"pos": Vector3(-18.0, 0.0, 71.5), "scale": 0.90, "tint": mat_canopy_b},
	]
	for i: int in range(tree_specs.size()):
		var spec: Dictionary = tree_specs[i]
		_build_meadow_tree(foliage_group, "MeadowTree_%d" % i, spec["pos"] as Vector3, float(spec["scale"]), mat_wood, spec["tint"] as Material)

	# Gentle meadow mounds & wildflower clusters
	_build_meadow_mound(foliage_group, "MoundWest", Vector3(-15.5, 0.0, 44.0), Vector3(6.5, 0.9, 5.5), mat_grass_deep)
	_build_meadow_mound(foliage_group, "MoundEast", Vector3(15.0, 0.0, 46.0), Vector3(7.0, 1.0, 6.0), mat_grass_deep)
	_build_meadow_mound(foliage_group, "MoundSouthEast", Vector3(18.5, 0.0, 74.0), Vector3(8.0, 1.2, 7.0), mat_grass_deep)

	var flower_spots: Array[Vector3] = [
		Vector3(-5.5, 0.0, 29.0), Vector3(6.2, 0.0, 31.5), Vector3(-6.8, 0.0, 53.0),
		Vector3(6.8, 0.0, 54.5), Vector3(-5.0, 0.0, 67.5), Vector3(7.5, 0.0, 69.0),
		Vector3(-19.5, 0.0, 65.5), Vector3(-28.5, 0.0, 62.0),
	]
	for i: int in range(flower_spots.size()):
		_build_wildflower_patch(foliage_group, "Wildflowers_%d" % i, flower_spots[i], mat_grass_deep)

	# Mossy rock outcrops
	_build_rock_outcrop(foliage_group, "RockNorthWest", Vector3(-9.0, 0.0, 32.0), 1.0, mat_stone_moss)
	_build_rock_outcrop(foliage_group, "RockBrookEast", Vector3(9.5, 0.0, 61.5), 1.2, mat_stone)
	_build_rock_outcrop(foliage_group, "RockGladeEntry", Vector3(-15.0, 0.0, 60.5), 1.1, mat_stone_moss)

	# 5. Optional Subzone: Collapsed Statue Glade (around (-24, 0, 64))
	var statue_group: Node3D = Node3D.new()
	statue_group.name = "CollapsedStatueGlade"
	root.add_child(statue_group)

	_build_collapsed_statue_glade(statue_group, Vector3(-24.5, 0.0, 62.5), mat_stone, mat_stone_moss, mat_grass_deep)

	# 6. Main Objective Area: Briar Overlook (Z = +80..+98, X = -14..+14, plateau Y = 1.4)
	var overlook_group: Node3D = Node3D.new()
	overlook_group.name = "BriarOverlook"
	root.add_child(overlook_group)

	_build_briar_overlook(overlook_group, mat_stone, mat_stone_moss, mat_briar, mat_rune_glow, lantern_lights)

	# 7. Natural Geographic Boundaries (Tree lines & rocky ridges enclosing X=-40..40, Z=20..102)
	var bounds_group: Node3D = Node3D.new()
	bounds_group.name = "MeadowBoundaries"
	root.add_child(bounds_group)

	# West & East rocky meadow ridges with collision
	_add_static_box(bounds_group, "RidgeWest", Vector3(-38.5, 1.6, 61.0), Vector3(3.0, 3.2, 82.0), mat_stone_moss)
	_add_static_box(bounds_group, "RidgeEast", Vector3(38.5, 1.6, 61.0), Vector3(3.0, 3.2, 82.0), mat_stone_moss)
	# South cliff behind Briar Overlook (low visual silhouette at +Z so camera view remains clean)
	_add_static_box(bounds_group, "RidgeSouth", Vector3(0.0, 1.2, 100.8), Vector3(80.0, 2.4, 2.4), mat_stone_moss)
	# North border flanks around gate road (X=-40..-5.5 and X=+5.5..+40 at Z=20.5)
	_add_static_box(bounds_group, "NorthFlankWest", Vector3(-22.5, 1.3, 20.5), Vector3(34.0, 2.6, 2.0), mat_stone_moss)
	_add_static_box(bounds_group, "NorthFlankEast", Vector3(22.5, 1.3, 20.5), Vector3(34.0, 2.6, 2.0), mat_stone_moss)

	# Dense perimeter treeline visuals along west/north flanks
	for i: int in range(10):
		var z_p: float = 25.0 + float(i) * 7.8
		_build_meadow_tree(bounds_group, "EdgeTreeW_%d" % i, Vector3(-35.5, 0.0, z_p), 1.35, mat_wood, mat_canopy_a)
		_build_meadow_tree(bounds_group, "EdgeTreeE_%d" % i, Vector3(35.0, 0.0, z_p), 1.30, mat_wood, mat_canopy_b)

	# 8. Spawns: Caravan NPC, Fast Travel Wagon, Chest, Meadow Enemies & 3 Main Objective Targets
	npc_spawns.append({
		"id": "traveling_merchant",
		"name": "Bram",
		"role": "Caravan Merchant",
		"species": Terms.SpeciesId.BADGER,
		"position": Vector3(-3.5, 0.0, 41.0),
		"facing_yaw": 0.4,
		"dialogue": "Rest by the fire! Potion refills are cheap here at Caravan Camp.",
		"subzone_id": Terms.SubzoneId.CARAVAN_CAMP,
	})

	interactable_spawns.append({
		"id": "meadow_caravan_camp",
		"type": "fast_travel_wagon",
		"position": Vector3(4.0, 0.0, 41.0),
		"subzone_id": Terms.SubzoneId.CARAVAN_CAMP,
		"metadata": {"fast_travel_id": "meadow_caravan_camp", "label": "Caravan Wagon"},
	})
	interactable_spawns.append({
		"id": "statue_glade_chest",
		"type": "treasure_chest",
		"position": Vector3(-26.0, 0.0, 66.0),
		"subzone_id": Terms.SubzoneId.COLLAPSED_STATUE,
		"metadata": {"rarity": "rare", "label": "Ancient Chest"},
	})

	# Regular Sunlit Meadow clearing encounters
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

	# Optional Collapsed Statue Glade: 2 guard enemies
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

	# Main Objective: Briar Overlook (3 objective targets: 2 thorn_boar + 1 Elite briar_warden)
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
	}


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

	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	var col: CollisionShape3D = CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)

	if visible_mesh:
		body.add_child(MeshFactory.make_mesh_instance(MeshFactory.create_box(size), mat, "Mesh"))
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


static func _build_caravan_camp(
	parent: Node3D,
	mat_dirt: Material,
	mat_canvas: Material,
	mat_wood: Material,
	mat_stone: Material,
	mat_iron: Material,
	mat_lantern_glow: Material,
	mat_ember_glow: Material,
	lantern_lights: Array[OmniLight3D],
	campfire_lights: Array[OmniLight3D]
) -> void:
	# Cozy camp clearing pad
	var pad: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_cylinder(7.8, 8.2, 0.03, 14), mat_dirt, "CampClearing", GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	pad.position = Vector3(0.0, 0.015, 42.0)
	parent.add_child(pad)

	# Low-poly canvas tent at (-5.5, 0.0, 40.0)
	var tent_body: StaticBody3D = StaticBody3D.new()
	tent_body.name = "MerchantTent"
	tent_body.position = Vector3(-5.8, 0.0, 39.8)
	tent_body.collision_layer = Terms.LAYER_WORLD
	tent_body.collision_mask = 0
	parent.add_child(tent_body)

	var tent_shape: BoxShape3D = BoxShape3D.new()
	tent_shape.size = Vector3(3.2, 2.0, 3.6)
	var tent_col: CollisionShape3D = CollisionShape3D.new()
	tent_col.shape = tent_shape
	tent_col.position = Vector3(0.0, 1.0, 0.0)
	tent_body.add_child(tent_col)

	var tent_mesh: ArrayMesh = MeshFactory.create_prism_roof(3.4, 2.3, 3.8)
	tent_body.add_child(MeshFactory.make_mesh_instance(tent_mesh, mat_canvas, "TentCanvas"))
	_add_visual_box(tent_body, "RidgePole", Vector3(0.0, 2.32, 0.0), Vector3(0.14, 0.14, 4.1), mat_wood)

	# Campfire at (0.0, 0.0, 40.5)
	var fire_pos: Vector3 = Vector3(0.0, 0.0, 40.5)
	for i: int in range(8):
		var a: float = float(i) * (TAU / 8.0)
		_add_visual_box(parent, "FireStone_%d" % i, fire_pos + Vector3(cos(a) * 0.65, 0.12, sin(a) * 0.65), Vector3(0.32, 0.24, 0.30), mat_stone)
	_add_visual_box(parent, "FireEmbers", fire_pos + Vector3(0.0, 0.14, 0.0), Vector3(0.65, 0.22, 0.65), mat_ember_glow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)

	var fire_light: OmniLight3D = OmniLight3D.new()
	fire_light.name = "CampfireLight"
	fire_light.position = fire_pos + Vector3(0.0, 0.85, 0.0)
	fire_light.light_color = Color(1.0, 0.64, 0.28)
	fire_light.light_energy = 1.65
	fire_light.omni_range = 9.0
	fire_light.omni_attenuation = 1.3
	parent.add_child(fire_light)
	campfire_lights.append(fire_light)

	# Lantern posts & wooden split-rail fence segments
	for idx: int in range(3):
		var l_pos: Vector3 = [Vector3(-4.2, 0.0, 36.8), Vector3(4.5, 0.0, 37.5), Vector3(-6.8, 0.0, 44.5)][idx]
		MainZoneBuilder._build_iron_lantern(parent, "CampLantern_%d" % idx, l_pos, mat_iron, mat_lantern_glow, lantern_lights)

	_add_static_box(parent, "CampFenceWest", Vector3(-7.8, 0.45, 42.0), Vector3(0.25, 0.90, 9.0), mat_wood)
	_add_static_box(parent, "CampFenceEast", Vector3(7.8, 0.45, 42.0), Vector3(0.25, 0.90, 8.0), mat_wood)


static func _build_wooden_footbridge(parent: Node3D, center: Vector3, mat_wood: Material, mat_plank: Material) -> void:
	var bridge: Node3D = Node3D.new()
	bridge.name = "WoodenFootbridge"
	bridge.position = center
	parent.add_child(bridge)

	# Gentle approach ramps over brook (Z = -2.2 .. +2.2 relative to Z=60)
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
	north_ramp.add_child(MeshFactory.make_mesh_instance(MeshFactory.create_box(ns.size), mat_plank, "NorthPlanks"))

	_add_static_box(bridge, "FootbridgeDeck", Vector3(0.0, 0.22, 0.0), Vector3(3.4, 0.24, 1.6), mat_plank)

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
	south_ramp.add_child(MeshFactory.make_mesh_instance(MeshFactory.create_box(ss.size), mat_plank, "SouthPlanks"))

	for x_p: float in [-1.6, 1.6]:
		for z_p: float in [-1.6, 0.0, 1.6]:
			_add_visual_box(bridge, "BridgePost", Vector3(x_p, 0.65, z_p), Vector3(0.18, 1.0, 0.18), mat_wood)


static func _build_meadow_tree(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	tree_scale: float,
	mat_wood: Material,
	mat_leaf: Material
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
	col_shape.radius = 0.42 * tree_scale
	col_shape.height = 2.0 * tree_scale
	var col: CollisionShape3D = CollisionShape3D.new()
	col.shape = col_shape
	col.position = Vector3(0.0, 1.0 * tree_scale, 0.0)
	body.add_child(col)

	var trunk: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_cylinder(0.24 * tree_scale, 0.38 * tree_scale, 2.2 * tree_scale, 6), mat_wood, "Trunk")
	trunk.position = Vector3(0.0, 1.1 * tree_scale, 0.0)
	tree.add_child(trunk)

	var crown_a: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_sphere(1.45 * tree_scale, 8, 5), mat_leaf, "CrownMain")
	crown_a.position = Vector3(0.0, 2.85 * tree_scale, 0.0)
	tree.add_child(crown_a)

	var crown_b: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_sphere(1.0 * tree_scale, 7, 4), mat_leaf, "CrownSub")
	crown_b.position = Vector3(0.65 * tree_scale, 2.45 * tree_scale, -0.35 * tree_scale)
	tree.add_child(crown_b)


static func _build_meadow_mound(parent: Node3D, node_name: String, pos: Vector3, size: Vector3, mat: Material) -> void:
	var mound: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_cylinder(size.x * 0.36, size.x * 0.55, size.y, 10), mat, node_name)
	mound.position = pos + Vector3(0.0, size.y * 0.45, 0.0)
	mound.scale = Vector3(1.0, 1.0, size.z / maxf(0.1, size.x))
	parent.add_child(mound)


static func _build_wildflower_patch(parent: Node3D, node_name: String, pos: Vector3, mat_tuft: Material) -> void:
	var patch: Node3D = Node3D.new()
	patch.name = node_name
	patch.position = pos
	parent.add_child(patch)

	var colors: Array[Color] = [
		Color(0.96, 0.84, 0.34),
		Color(0.94, 0.50, 0.68),
		Color(0.70, 0.56, 0.94),
		Color(0.96, 0.96, 0.92),
	]
	for i: int in range(4):
		var a: float = float(i) * 1.55
		var mat_fl: StandardMaterial3D = MeshFactory.make_matte_material(colors[i], 0.8)
		var tuft: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_box(Vector3(0.28, 0.16, 0.28)), mat_tuft, "Tuft_%d" % i, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		tuft.position = Vector3(cos(a) * 0.55, 0.08, sin(a) * 0.55)
		patch.add_child(tuft)
		var bloom: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_sphere(0.14, 5, 3), mat_fl, "Bloom_%d" % i, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		bloom.position = Vector3(cos(a) * 0.55, 0.22, sin(a) * 0.55)
		patch.add_child(bloom)


static func _build_rock_outcrop(parent: Node3D, node_name: String, pos: Vector3, rock_scale: float, mat: Material) -> void:
	var body: StaticBody3D = _add_static_box(parent, node_name, pos + Vector3(0.0, 0.45 * rock_scale, 0.0), Vector3(1.5 * rock_scale, 0.9 * rock_scale, 1.3 * rock_scale), mat)
	_add_visual_box(body, "SideCrag", Vector3(0.6 * rock_scale, -0.15 * rock_scale, 0.3 * rock_scale), Vector3(0.9 * rock_scale, 0.6 * rock_scale, 0.8 * rock_scale), mat)


static func _build_collapsed_statue_glade(
	parent: Node3D,
	center: Vector3,
	mat_stone: Material,
	mat_moss: Material,
	mat_fern: Material
) -> void:
	# Mossy stone plinth
	_add_static_box(parent, "StatuePlinth", center + Vector3(-1.0, 0.45, -1.5), Vector3(3.6, 0.9, 3.2), mat_moss)
	# Colossal collapsed stone shoulder & torso emerging from moss
	var torso: StaticBody3D = _add_static_box(parent, "StatueShoulder", center + Vector3(-1.4, 1.15, -0.4), Vector3(2.8, 1.9, 2.4), mat_stone)
	torso.rotation = Vector3(0.24, 0.32, -0.18)

	# Colossal weathered tilted stone head
	var head: StaticBody3D = _add_static_box(parent, "StatueHead", center + Vector3(0.8, 0.95, 0.9), Vector3(1.9, 2.2, 1.9), mat_stone)
	head.rotation = Vector3(0.35, -0.42, 0.28)
	_add_visual_box(head, "StatueBrow", Vector3(0.0, 0.42, 0.92), Vector3(1.4, 0.35, 0.30), mat_moss)
	_add_visual_box(head, "StatueNose", Vector3(0.0, 0.0, 1.00), Vector3(0.35, 0.72, 0.32), mat_stone)

	# Fallen broken fluted pillar nearby
	var pillar: StaticBody3D = StaticBody3D.new()
	pillar.name = "BrokenPillar"
	pillar.position = center + Vector3(2.8, 0.55, -1.6)
	pillar.rotation = Vector3(0.12, 0.65, PI * 0.46)
	pillar.collision_layer = Terms.LAYER_WORLD
	pillar.collision_mask = 0
	parent.add_child(pillar)
	var p_shape: CylinderShape3D = CylinderShape3D.new()
	p_shape.radius = 0.55
	p_shape.height = 3.2
	var p_col: CollisionShape3D = CollisionShape3D.new()
	p_col.shape = p_shape
	pillar.add_child(p_col)
	pillar.add_child(MeshFactory.make_mesh_instance(MeshFactory.create_cylinder(0.55, 0.55, 3.2, 8), mat_moss, "PillarMesh"))

	# Moss & fern tufts around the ruins
	for i: int in range(5):
		_add_visual_box(parent, "RuinsFern_%d" % i, center + Vector3(-2.5 + float(i) * 1.3, 0.20, 2.2 - float(i % 2) * 3.8), Vector3(0.8, 0.4, 0.8), mat_fern)


static func _build_briar_overlook(
	parent: Node3D,
	mat_stone: Material,
	mat_moss: Material,
	mat_briar: Material,
	mat_rune: Material,
	lantern_lights: Array[OmniLight3D]
) -> void:
	# Gentle approach ramp from Z=74 (Y=0) to Z=81 (Y=1.4), width X=-8..+8 (~11.3 deg slope)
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

	# Plateau floor: X=-14..+14, Z=+81..+98, top surface at Y = 1.4
	_add_static_box(parent, "OverlookPlateau", Vector3(0.0, 0.20, 89.5), Vector3(28.0, 2.40, 17.0), mat_moss)

	# Weathered stone sanctuary circle at (0, 1.42, 90)
	var ring: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_cylinder(6.2, 6.4, 0.05, 18), mat_stone, "SanctuaryCircle", GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	ring.position = Vector3(0.0, 1.42, 90.0)
	parent.add_child(ring)

	# Thorny briar arches & monoliths placed on -X and -Z flank so +X/+Z isometric camera view is unobstructed!
	_add_static_box(parent, "BriarArchWest", Vector3(-11.5, 2.8, 86.0), Vector3(1.6, 2.8, 1.8), mat_briar)
	_add_static_box(parent, "BriarArchNorthWest", Vector3(-8.5, 2.9, 82.0), Vector3(1.8, 3.0, 1.5), mat_briar)
	_add_visual_box(parent, "BriarArchSpan", Vector3(-10.0, 4.1, 84.0), Vector3(4.5, 0.7, 1.2), mat_briar)

	# Glowing twilight rune stones around sanctuary perimeter
	for i: int in range(6):
		var angle: float = float(i) * (TAU / 6.0)
		var r_pos: Vector3 = Vector3(cos(angle) * 7.2, 1.4, 90.0 + sin(angle) * 6.2)
		_add_static_box(parent, "RunePillar_%d" % i, r_pos + Vector3(0.0, 0.55, 0.0), Vector3(0.65, 1.1, 0.65), mat_stone)
		_add_visual_box(parent, "RuneGlow_%d" % i, r_pos + Vector3(0.0, 0.75, 0.0), Vector3(0.72, 0.26, 0.72), mat_rune, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)

	# Twilight lantern light near sanctuary
	var twilight_light: OmniLight3D = OmniLight3D.new()
	twilight_light.name = "SanctuaryTwilightGlow"
	twilight_light.position = Vector3(0.0, 3.2, 87.5)
	twilight_light.light_color = Color(0.74, 0.56, 1.0)
	twilight_light.light_energy = 1.35
	twilight_light.omni_range = 12.0
	parent.add_child(twilight_light)
	lantern_lights.append(twilight_light)
