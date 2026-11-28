class_name MainZoneBuilder
extends RefCounted
## Builds the cozy Main Zone capital district (Sunlit Plaza, shimmering Canal &
## Arched Stone Bridge, raised Canal Terrace + Training Grounds, Adventurers' Gate,
## and scenic backdrop) with LAYER_WORLD static collision and wave-3 spawn markers.


static func build(parent: Node3D = null) -> Dictionary:
	var root: Node3D = Node3D.new()
	root.name = "MainZone"
	if parent != null:
		parent.add_child(root)

	var lantern_lights: Array[OmniLight3D] = []
	var emissive_materials: Array[StandardMaterial3D] = []
	var npc_spawns: Array[Dictionary] = []
	var enemy_spawns: Array[Dictionary] = []
	var interactable_spawns: Array[Dictionary] = []
	var player_spawns: Array[Vector3] = [
		Vector3(-2.0, 0.2, -2.0),
		Vector3(2.0, 0.2, -2.0),
	]
	var subzone_regions: Array[Dictionary] = [
		{
			"zone_id": Terms.ZoneId.MAIN_ZONE,
			"subzone_id": Terms.SubzoneId.SUNLIT_PLAZA,
			"name": Terms.subzone_name(Terms.SubzoneId.SUNLIT_PLAZA),
			"min_pos": Vector3(-16.0, -1.0, -18.0),
			"max_pos": Vector3(10.0, 6.0, 10.0),
		},
		{
			"zone_id": Terms.ZoneId.MAIN_ZONE,
			"subzone_id": Terms.SubzoneId.CANAL_TERRACE,
			"name": Terms.subzone_name(Terms.SubzoneId.CANAL_TERRACE),
			"min_pos": Vector3(10.0, -1.0, -18.0),
			"max_pos": Vector3(26.0, 6.0, 12.0),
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
	var mat_gold: StandardMaterial3D = MeshFactory.make_matte_material(Color(0.92, 0.74, 0.28), 0.38, 0.35)
	var mat_iron: StandardMaterial3D = MeshFactory.make_matte_material(Color(0.20, 0.21, 0.24), 0.55, 0.40)
	var mat_water: StandardMaterial3D = MeshFactory.make_water_material(Color(0.18, 0.58, 0.70, 0.84))
	var mat_canal_bed: StandardMaterial3D = MeshFactory.make_stone_material(Color(0.20, 0.34, 0.38))

	var mat_window_glow: StandardMaterial3D = MeshFactory.make_emissive_material(Color(1.0, 0.78, 0.38), 1.6)
	var mat_lantern_glow: StandardMaterial3D = MeshFactory.make_emissive_material(Color(1.0, 0.82, 0.44), 2.1)
	emissive_materials.append(mat_window_glow)
	emissive_materials.append(mat_lantern_glow)

	# 1. Ground slabs & navigable floors
	var ground_group: Node3D = Node3D.new()
	ground_group.name = "GroundAndTerraces"
	root.add_child(ground_group)

	# West & Sunlit Plaza main floor: X = -26..+10.5, Z = -24..+14 (top at Y = 0.0)
	_add_static_box(ground_group, "PlazaGround", Vector3(-7.75, -0.30, -5.0), Vector3(36.5, 0.60, 38.0), mat_plaza)
	# South Adventurers' Gate approach & exit road: X = -10..+10, Z = +14..+20 (top at Y = 0.0)
	_add_static_box(ground_group, "GateApproachFloor", Vector3(0.0, -0.30, 17.0), Vector3(20.0, 0.60, 6.0), mat_cobble_road)
	# Decorative cobblestone avenue strip from plaza through gate (Z = 6..20)
	_add_visual_box(ground_group, "GateAvenue", Vector3(0.0, 0.015, 13.0), Vector3(6.2, 0.03, 14.0), mat_cobble_road, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)

	# Circular floral mosaic medallion at (0, 0.02, -4)
	_build_mosaic_medallion(ground_group, Vector3(0.0, 0.02, -4.0), mat_plaza_trim, mat_plaster_cream, mat_banner_crimson, mat_gold)

	# 2. Shimmering Canal (X = +10.5..+16.5, Y = -0.6) & Embankments
	var canal_group: Node3D = Node3D.new()
	canal_group.name = "CanalAndBridge"
	root.add_child(canal_group)

	_add_static_box(canal_group, "CanalBed", Vector3(13.5, -1.65, -3.0), Vector3(6.2, 0.50, 42.0), mat_canal_bed)
	_add_visual_box(canal_group, "CanalWater", Vector3(13.5, -0.60, -3.0), Vector3(5.8, 0.12, 42.0), mat_water, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)

	# Embankment walls + balustrades (with clean opening at Z = -5.8 .. -2.2 for the arched bridge!)
	_add_static_box(canal_group, "WestEmbankment", Vector3(10.35, -0.55, -3.0), Vector3(0.5, 1.1, 42.0), mat_stone_wall)
	_add_static_box(canal_group, "EastEmbankment", Vector3(16.65, 0.15, -3.0), Vector3(0.5, 2.5, 42.0), mat_stone_wall)

	# Balustrades along plaza edge (X = 10.25) leaving bridge gap Z = -5.8 .. -2.2
	_build_balustrade_segment(canal_group, Vector3(10.25, 0.0, -12.0), 12.0, mat_stone_wall, mat_stone_dark)
	_build_balustrade_segment(canal_group, Vector3(10.25, 0.0, 5.0), 14.0, mat_stone_wall, mat_stone_dark)
	# Balustrades along terrace edge (X = 16.75, Y = 1.4) leaving bridge gap Z = -5.8 .. -2.2
	_build_balustrade_segment(canal_group, Vector3(16.75, 1.4, -12.0), 12.0, mat_stone_wall, mat_stone_dark)
	_build_balustrade_segment(canal_group, Vector3(16.75, 1.4, 5.0), 14.0, mat_stone_wall, mat_stone_dark)

	# Raised Canal Terrace floor: X = +16.7..+26.5, Z = -22..+14, top at Y = +1.4
	_add_static_box(ground_group, "CanalTerraceGround", Vector3(21.6, 0.20, -4.0), Vector3(9.8, 2.40, 36.0), mat_plaza)
	_add_visual_box(ground_group, "TerraceTrim", Vector3(21.6, 1.41, -4.0), Vector3(8.6, 0.02, 26.0), mat_plaza_trim, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)

	# Arched Stone Bridge at Z = -4 (gentle navigable ramps <= 20 deg connecting Y=0 plaza to Y=1.4 terrace)
	_build_arched_bridge(canal_group, Vector3(13.5, 0.0, -4.0), mat_stone_wall, mat_stone_dark, mat_vine, mat_lantern_glow, lantern_lights)

	# 3. North Edge Townhouses (-Z edge, Z = -17) + 3 Striped Market Stalls
	var buildings_group: Node3D = Node3D.new()
	buildings_group.name = "PlazaBuildingsAndMarket"
	root.add_child(buildings_group)

	_build_townhouse(buildings_group, "TownhouseWest", Vector3(-12.5, 0.0, -18.0), Vector3(6.6, 4.4, 4.6), mat_plaster_cream, mat_terracotta_roof, mat_wood, mat_window_glow, mat_vine)
	_build_townhouse(buildings_group, "TownhouseCenter", Vector3(-4.5, 0.0, -18.2), Vector3(7.4, 5.0, 4.8), mat_plaster_peach, mat_slate_roof, mat_wood, mat_window_glow, mat_vine)
	_build_townhouse(buildings_group, "TownhouseEast", Vector3(4.2, 0.0, -18.0), Vector3(7.2, 4.6, 4.6), mat_plaster_cream, mat_terracotta_roof, mat_wood, mat_window_glow, mat_vine)

	# West edge (-X) Guild Hall / Side Townhouses (keeps foreground +X/+Z completely clear)
	_build_townhouse(buildings_group, "GuildhallWestNorth", Vector3(-18.8, 0.0, -11.5), Vector3(5.2, 4.6, 7.6), mat_stone_wall, mat_terracotta_roof, mat_wood, mat_window_glow, mat_vine)
	_build_townhouse(buildings_group, "CraftshopWestSouth", Vector3(-19.0, 0.0, -1.0), Vector3(5.0, 4.0, 7.0), mat_plaster_cream, mat_slate_roof, mat_wood, mat_window_glow, mat_vine)

	# 3 Striped Market Stalls along Z = -13.8
	var mat_stall_red: StandardMaterial3D = MeshFactory.make_matte_material(Color(0.82, 0.22, 0.20), 0.85)
	var mat_stall_cream: StandardMaterial3D = MeshFactory.make_matte_material(Color(0.96, 0.92, 0.82), 0.85)
	var mat_stall_green: StandardMaterial3D = MeshFactory.make_matte_material(Color(0.18, 0.50, 0.28), 0.85)
	var mat_stall_lavender: StandardMaterial3D = MeshFactory.make_matte_material(Color(0.62, 0.44, 0.80), 0.85)

	_build_market_stall(buildings_group, "FruitStall", Vector3(-9.5, 0.0, -13.8), mat_wood, mat_stall_red, mat_stall_cream, "fruit")
	_build_market_stall(buildings_group, "BookStall", Vector3(-2.5, 0.0, -13.8), mat_wood, mat_stall_green, mat_stall_green, "books")
	_build_market_stall(buildings_group, "FlowerStall", Vector3(4.5, 0.0, -13.8), mat_wood, mat_stall_lavender, mat_stall_cream, "flowers")

	# Canal Terrace Cozy Inn / Starting Home facade (on -Z edge at Y = 1.4) + Training Grounds corner
	var terrace_group: Node3D = Node3D.new()
	terrace_group.name = "CanalTerraceDetails"
	root.add_child(terrace_group)

	_build_townhouse(terrace_group, "CozyInnFacade", Vector3(21.5, 1.4, -15.8), Vector3(6.8, 4.4, 4.6), mat_plaster_peach, mat_terracotta_roof, mat_wood, mat_window_glow, mat_vine)
	# Adventurers' Guild Banner Post on Terrace
	_build_banner_post(terrace_group, "GuildBannerPost", Vector3(18.8, 1.4, -9.2), mat_iron, mat_banner_crimson, mat_gold)
	# Training Grounds corner props (leaving (21.0, 1.4, -4.0) open for Training Dummy interactable)
	_build_training_grounds_props(terrace_group, Vector3(21.0, 1.4, -4.0), mat_wood, mat_wood_light, mat_iron, mat_stone_dark)

	# 4. Plaza greenery, planters, crates, banners & glowing iron lanterns
	var props_group: Node3D = Node3D.new()
	props_group.name = "PlazaPropsAndLanterns"
	root.add_child(props_group)

	var lantern_positions: Array[Vector3] = [
		Vector3(-12.5, 0.0, -11.5),
		Vector3(7.8, 0.0, -11.5),
		Vector3(10.25, 0.0, -6.4),
		Vector3(10.25, 0.0, -1.6),
		Vector3(16.75, 1.4, -6.4),
		Vector3(16.75, 1.4, -1.6),
		Vector3(23.5, 1.4, -10.5),
		Vector3(-4.2, 0.0, 10.5),
		Vector3(4.2, 0.0, 10.5),
	]
	for idx: int in range(lantern_positions.size()):
		_build_iron_lantern(props_group, "PlazaLantern_%d" % idx, lantern_positions[idx], mat_iron, mat_lantern_glow, lantern_lights)

	# Plaza trees in stone planters (matching cozy plaza composition)
	_build_plaza_tree_planter(props_group, "TreePlanterNW", Vector3(-13.8, 0.0, -9.0), mat_stone_wall, mat_wood, mat_foliage_bright)
	_build_plaza_tree_planter(props_group, "TreePlanterCanal", Vector3(7.2, 0.0, -0.5), mat_stone_wall, mat_wood, mat_foliage)
	_build_plaza_tree_planter(props_group, "TreePlanterSW", Vector3(-12.5, 0.0, 5.5), mat_stone_wall, mat_wood, mat_foliage_bright)

	# Crimson heraldic banners & crates
	_build_banner_post(props_group, "PlazaBannerSouth", Vector3(-5.0, 0.0, 5.5), mat_iron, mat_banner_crimson, mat_gold)
	_build_banner_post(props_group, "PlazaBannerNorth", Vector3(8.5, 0.0, -15.0), mat_iron, mat_banner_crimson, mat_gold)
	_build_crate_cluster(props_group, Vector3(-14.2, 0.0, -13.2), mat_wood, mat_wood_light)
	_build_flower_box(props_group, Vector3(-6.2, 0.0, -13.5), mat_wood, mat_foliage_bright)
	_build_flower_box(props_group, Vector3(1.0, 0.0, -13.5), mat_wood, mat_foliage_bright)

	# 5. Adventurers' Gate (Z = +10 .. +20, X = -6 .. +6) + City Wall Flanks
	var gate_group: Node3D = Node3D.new()
	gate_group.name = "AdventurersGate"
	root.add_child(gate_group)

	_build_adventurers_gate(gate_group, mat_stone_wall, mat_stone_dark, mat_wood, mat_banner_crimson, mat_gold, mat_iron, mat_lantern_glow, lantern_lights)

	# Natural boundary cliffs/hedges/walls enclosing Main Zone (leaving gate road X=-4.5..4.5 open south!)
	var bounds_group: Node3D = Node3D.new()
	bounds_group.name = "NaturalBoundaries"
	root.add_child(bounds_group)

	_add_static_box(bounds_group, "NorthBoundary", Vector3(0.0, 1.5, -20.8), Vector3(54.0, 3.0, 1.6), mat_stone_dark, false)
	_add_static_box(bounds_group, "WestBoundary", Vector3(-22.2, 1.5, -1.0), Vector3(1.6, 3.0, 42.0), mat_stone_dark, false)
	# East terrace low stone parapet (keeps foreground +X clear visually while preventing falling off)
	_add_static_box(bounds_group, "EastTerraceParapet", Vector3(25.6, 1.85, -4.0), Vector3(0.8, 0.9, 34.0), mat_stone_wall)
	# South wall flanks west & east of Adventurers' Gate
	_add_static_box(bounds_group, "SouthWallWest", Vector3(-13.8, 1.1, 15.5), Vector3(16.0, 2.2, 1.8), mat_stone_wall)
	_add_static_box(bounds_group, "SouthWallEast", Vector3(15.6, 1.5, 15.5), Vector3(19.6, 3.0, 1.8), mat_stone_wall)
	# Decorative hedges & trees along wall flanks
	_build_hedge_row(bounds_group, Vector3(-13.5, 0.0, 13.8), 14.0, mat_foliage)
	_build_hedge_row(bounds_group, Vector3(14.5, 0.0, 13.8), 14.0, mat_foliage)

	# 6. Scenic Capital Backdrop beyond playable edges (-Z and -X hillside/rooftops/trees)
	_build_scenic_backdrop(root, mat_plaster_cream, mat_plaster_peach, mat_terracotta_roof, mat_slate_roof, mat_stone_wall, mat_foliage, mat_foliage_bright)

	# 7. NPC & Interactable Spawn Markers (Wave 3 instantiates interactive scenes)
	npc_spawns.append({
		"id": "pippin_grocer",
		"name": "Pippin",
		"role": "Fruit Merchant",
		"species": Terms.SpeciesId.RABBIT,
		"position": Vector3(-9.5, 0.0, -12.0),
		"facing_yaw": 0.0,
		"dialogue": "Fresh sun-ripened oranges! Stock up before heading past the gate.",
		"subzone_id": Terms.SubzoneId.SUNLIT_PLAZA,
	})
	npc_spawns.append({
		"id": "bramble_scribe",
		"name": "Bramble",
		"role": "Guild Chronicler",
		"species": Terms.SpeciesId.OWL,
		"position": Vector3(-2.5, 0.0, -12.0),
		"facing_yaw": 0.0,
		"dialogue": "Every Story Arc begins with a single page. Have you visited the Collapsed Statue?",
		"subzone_id": Terms.SubzoneId.SUNLIT_PLAZA,
	})
	npc_spawns.append({
		"id": "petal_florist",
		"name": "Petal",
		"role": "Florist",
		"species": Terms.SpeciesId.CAT,
		"position": Vector3(4.5, 0.0, -12.0),
		"facing_yaw": 0.0,
		"dialogue": "Meadow blooms smell sweetest right after dawn!",
		"subzone_id": Terms.SubzoneId.SUNLIT_PLAZA,
	})
	npc_spawns.append({
		"id": "guild_instructor",
		"name": "Sergeant Oak",
		"role": "Training Master",
		"species": Terms.SpeciesId.BEAR,
		"position": Vector3(19.2, 1.4, -7.0),
		"facing_yaw": -0.4,
		"dialogue": "Test your weapons and Cooperative Ability Synergies on the dummy anytime!",
		"subzone_id": Terms.SubzoneId.CANAL_TERRACE,
	})
	npc_spawns.append({
		"id": "captain_rowan",
		"name": "Captain Rowan",
		"role": "Gate Warden",
		"species": Terms.SpeciesId.STAG,
		"position": Vector3(-4.0, 0.0, 11.2),
		"facing_yaw": 0.4,
		"dialogue": "Thorn boars and a Briar Warden have claimed the Overlook in Sunlit Meadow. Stay sharp!",
		"subzone_id": Terms.SubzoneId.ADVENTURERS_GATE,
	})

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

	return {
		"root": root,
		"lantern_lights": lantern_lights,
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


static func _build_balustrade_segment(
	parent: Node3D,
	center: Vector3,
	length_z: float,
	mat_stone: Material,
	mat_cap: Material
) -> void:
	_add_static_box(parent, "BalustradeWall", center + Vector3(0.0, 0.45, 0.0), Vector3(0.36, 0.90, length_z), mat_stone)
	_add_visual_box(parent, "BalustradeCap", center + Vector3(0.0, 0.94, 0.0), Vector3(0.46, 0.12, length_z + 0.1), mat_cap)


static func _build_arched_bridge(
	parent: Node3D,
	center: Vector3,
	mat_stone: Material,
	mat_dark: Material,
	mat_vine: Material,
	mat_glow: Material,
	lantern_lights: Array[OmniLight3D]
) -> void:
	var bridge: Node3D = Node3D.new()
	bridge.name = "ArchedStoneBridge"
	bridge.position = center
	parent.add_child(bridge)

	# West ramp: X = -4.7 .. 0.0 (world X = 8.8 .. 13.5), Y rises 0.0 -> 1.65 (angle ~ 19.3 deg <= 28 deg)
	_add_sloped_ramp(bridge, "WestBridgeRamp", Vector3(-4.7, 0.0, 0.0), Vector3(0.0, 1.65, 0.0), 3.6, mat_stone)
	# Center flat span: X = -0.3 .. +0.7, Y = 1.65
	_add_static_box(bridge, "BridgeCrown", Vector3(0.2, 1.45, 0.0), Vector3(1.2, 0.40, 3.6), mat_stone)
	# East gentle ramp: X = 0.0 .. +4.1 (world X = 13.5 .. 17.6), Y drops 1.65 -> 1.40 (~3.5 deg)
	_add_sloped_ramp(bridge, "EastBridgeRamp", Vector3(0.0, 1.65, 0.0), Vector3(4.1, 1.40, 0.0), 3.6, mat_stone)

	# Visual stone arch & bridge piers underneath
	_add_visual_box(bridge, "BridgePierWest", Vector3(-2.8, 0.1, 0.0), Vector3(0.9, 2.2, 3.8), mat_dark)
	_add_visual_box(bridge, "BridgePierEast", Vector3(2.8, 0.2, 0.0), Vector3(0.9, 2.4, 3.8), mat_dark)
	# Low decorative side curbs (height 0.45m so players & bridge stay visually crisp)
	_add_static_box(bridge, "BridgeRailNorth", Vector3(0.0, 1.75, -1.75), Vector3(7.6, 0.65, 0.26), mat_dark)
	_add_static_box(bridge, "BridgeRailSouth", Vector3(0.0, 1.75, 1.75), Vector3(7.6, 0.65, 0.26), mat_dark)

	# Draped vines on bridge flanks
	_add_visual_box(bridge, "BridgeVineN", Vector3(0.0, 1.20, -1.90), Vector3(2.4, 0.85, 0.12), mat_vine)
	_add_visual_box(bridge, "BridgeVineS", Vector3(0.5, 1.15, 1.90), Vector3(2.2, 0.90, 0.12), mat_vine)

	# Crown lantern posts on bridge north edge (keeps south foreground cleaner)
	var iron: StandardMaterial3D = MeshFactory.make_matte_material(Color(0.20, 0.21, 0.24), 0.55, 0.4)
	_build_iron_lantern(bridge, "BridgeLantern", Vector3(0.0, 2.0, -1.75), iron, mat_glow, lantern_lights)


static func _add_sloped_ramp(
	parent: Node3D,
	node_name: String,
	start_pos: Vector3,
	end_pos: Vector3,
	width_z: float,
	mat: Material
) -> void:
	var dx: float = end_pos.x - start_pos.x
	var dy: float = end_pos.y - start_pos.y
	var length: float = sqrt(dx * dx + dy * dy)
	var angle_z: float = atan2(dy, dx)
	var mid: Vector3 = (start_pos + end_pos) * 0.5
	var thickness: float = 0.45

	var body: StaticBody3D = StaticBody3D.new()
	body.name = node_name
	body.position = mid + Vector3(0.0, -thickness * 0.5 * cos(angle_z), 0.0)
	body.rotation.z = angle_z
	body.collision_layer = Terms.LAYER_WORLD
	body.collision_mask = 0
	parent.add_child(body)

	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(length + 0.15, thickness, width_z)
	var col: CollisionShape3D = CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)

	var mi: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_box(shape.size), mat, "Mesh")
	body.add_child(mi)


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
	var house: Node3D = Node3D.new()
	house.name = node_name
	house.position = pos
	parent.add_child(house)

	_add_static_box(house, "Body", Vector3(0.0, size.y * 0.5, 0.0), size, mat_wall)

	# Pitched terracotta/slate roof using MeshFactory.create_prism_roof
	var roof_mesh: ArrayMesh = MeshFactory.create_prism_roof(size.x + 0.6, size.y * 0.48, size.z + 0.6)
	var roof: MeshInstance3D = MeshFactory.make_mesh_instance(roof_mesh, mat_roof, "Roof")
	roof.position = Vector3(0.0, size.y, 0.0)
	house.add_child(roof)

	# Timber framing & stone chimney
	_add_visual_box(house, "TimberBeam", Vector3(0.0, size.y * 0.52, size.z * 0.5 + 0.03), Vector3(size.x + 0.08, 0.18, 0.10), mat_wood)
	_add_visual_box(house, "Door", Vector3(0.0, 0.95, size.z * 0.5 + 0.04), Vector3(1.15, 1.9, 0.12), mat_wood)

	# Warm glowing arched windows
	for x_off: float in [-size.x * 0.28, size.x * 0.28]:
		_add_visual_box(house, "WindowUpper", Vector3(x_off, size.y * 0.72, size.z * 0.5 + 0.05), Vector3(0.75, 0.95, 0.08), mat_window, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		var arch: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_cylinder(0.37, 0.37, 0.08, 8), mat_window, "WindowArch", GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		arch.position = Vector3(x_off, size.y * 0.72 + 0.46, size.z * 0.5 + 0.05)
		arch.rotation.x = PI * 0.5
		house.add_child(arch)

	# Draped ivy/vines
	_add_visual_box(house, "IvyLeft", Vector3(-size.x * 0.40, size.y * 0.62, size.z * 0.5 + 0.08), Vector3(0.75, 1.6, 0.12), mat_vine)
	_add_visual_box(house, "IvyRight", Vector3(size.x * 0.36, size.y * 0.78, size.z * 0.5 + 0.08), Vector3(0.65, 1.1, 0.12), mat_vine)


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

	# Counter & posts
	_add_static_box(stall, "Counter", Vector3(0.0, 0.50, 0.35), Vector3(3.2, 1.0, 1.0), mat_wood)
	for x_post: float in [-1.45, 1.45]:
		_add_visual_box(stall, "PostFront", Vector3(x_post, 1.25, 0.78), Vector3(0.14, 2.5, 0.14), mat_wood)
		_add_visual_box(stall, "PostBack", Vector3(x_post, 1.35, -0.78), Vector3(0.14, 2.7, 0.14), mat_wood)

	# Striped canopy awning
	var stripe_count: int = 6
	var stripe_w: float = 3.4 / float(stripe_count)
	for i: int in range(stripe_count):
		var mat_s: Material = mat_awning_a if (i % 2 == 0) else mat_awning_b
		var x_s: float = -1.7 + stripe_w * (float(i) + 0.5)
		var stripe: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_box(Vector3(stripe_w, 0.10, 1.9)), mat_s, "AwningStripe_%d" % i)
		stripe.position = Vector3(x_s, 2.52, 0.05)
		stripe.rotation.x = 0.24
		stall.add_child(stripe)

	# Theme goods (fruit, books, or flowers)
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


static func _build_iron_lantern(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	mat_iron: Material,
	mat_glow: Material,
	lantern_lights: Array[OmniLight3D]
) -> void:
	var post: Node3D = Node3D.new()
	post.name = node_name
	post.position = pos
	parent.add_child(post)

	var pole: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_cylinder(0.08, 0.12, 2.2, 6), mat_iron, "Pole")
	pole.position = Vector3(0.0, 1.1, 0.0)
	post.add_child(pole)

	var bulb: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_box(Vector3(0.28, 0.34, 0.28)), mat_glow, "LanternBulb", GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	bulb.position = Vector3(0.0, 2.28, 0.0)
	post.add_child(bulb)

	var cap: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_cone(0.26, 0.22, 4), mat_iron, "LanternCap")
	cap.position = Vector3(0.0, 2.54, 0.0)
	cap.rotation.y = PI * 0.25
	post.add_child(cap)

	var omni: OmniLight3D = OmniLight3D.new()
	omni.name = "LanternLight"
	omni.position = Vector3(0.0, 2.30, 0.0)
	omni.light_color = Color(1.0, 0.78, 0.42)
	omni.light_energy = 1.5
	omni.omni_range = 8.5
	omni.omni_attenuation = 1.4
	omni.shadow_enabled = false
	post.add_child(omni)
	lantern_lights.append(omni)


static func _build_plaza_tree_planter(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	mat_stone: Material,
	mat_wood: Material,
	mat_leaf: Material
) -> void:
	var group: Node3D = Node3D.new()
	group.name = node_name
	group.position = pos
	parent.add_child(group)

	var planter: StaticBody3D = StaticBody3D.new()
	planter.collision_layer = Terms.LAYER_WORLD
	planter.collision_mask = 0
	group.add_child(planter)

	var cyl_shape: CylinderShape3D = CylinderShape3D.new()
	cyl_shape.radius = 1.05
	cyl_shape.height = 0.8
	var col: CollisionShape3D = CollisionShape3D.new()
	col.shape = cyl_shape
	col.position = Vector3(0.0, 0.4, 0.0)
	planter.add_child(col)

	var rim: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_cylinder(1.05, 1.15, 0.55, 8), mat_stone, "PlanterRim")
	rim.position = Vector3(0.0, 0.275, 0.0)
	group.add_child(rim)

	var trunk: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_cylinder(0.22, 0.30, 2.1, 6), mat_wood, "Trunk")
	trunk.position = Vector3(0.0, 1.35, 0.0)
	group.add_child(trunk)

	var canopy_a: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_sphere(1.25, 8, 5), mat_leaf, "CanopyMain")
	canopy_a.position = Vector3(0.0, 2.85, 0.0)
	group.add_child(canopy_a)

	var canopy_b: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_sphere(0.85, 7, 4), mat_leaf, "CanopySide")
	canopy_b.position = Vector3(0.55, 2.55, -0.4)
	group.add_child(canopy_b)


static func _build_banner_post(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	mat_iron: Material,
	mat_crimson: Material,
	mat_gold: Material
) -> void:
	var b: Node3D = Node3D.new()
	b.name = node_name
	b.position = pos
	parent.add_child(b)

	_add_visual_box(b, "Pole", Vector3(0.0, 1.4, 0.0), Vector3(0.12, 2.8, 0.12), mat_iron)
	_add_visual_box(b, "Crossbar", Vector3(0.45, 2.6, 0.0), Vector3(0.95, 0.08, 0.08), mat_iron)
	_add_visual_box(b, "Cloth", Vector3(0.48, 1.95, 0.0), Vector3(0.75, 1.2, 0.04), mat_crimson)
	_add_visual_box(b, "Emblem", Vector3(0.48, 2.0, 0.03), Vector3(0.24, 0.34, 0.04), mat_gold)


static func _build_training_grounds_props(
	parent: Node3D,
	dummy_pos: Vector3,
	mat_wood: Material,
	mat_wood_light: Material,
	mat_iron: Material,
	mat_stone: Material
) -> void:
	var tg: Node3D = Node3D.new()
	tg.name = "TrainingGroundsProps"
	tg.position = dummy_pos
	parent.add_child(tg)

	# Weapon rack & practice target placed neatly beside (21.0, 1.4, -4.0)
	_add_static_box(tg, "WeaponRack", Vector3(2.4, 0.65, -2.5), Vector3(0.5, 1.3, 1.8), mat_wood)
	_add_visual_box(tg, "PracticeSwordA", Vector3(2.3, 0.95, -2.9), Vector3(0.08, 0.95, 0.08), mat_iron)
	_add_visual_box(tg, "PracticeSwordB", Vector3(2.3, 0.95, -2.1), Vector3(0.08, 0.95, 0.08), mat_wood_light)

	# Low stone training circle pad under dummy_pos (flush, no extra obstacle)
	var pad: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_cylinder(1.5, 1.6, 0.04, 12), mat_stone, "TrainingPad", GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	pad.position = Vector3(0.0, 0.02, 0.0)
	tg.add_child(pad)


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
	# Twin watchtower piers flanking X = -4.5 .. +4.5 clear opening at Z = 15.5
	_add_static_box(parent, "GateTowerWest", Vector3(-5.5, 2.0, 15.5), Vector3(2.2, 4.0, 2.4), mat_stone)
	_add_static_box(parent, "GateTowerEast", Vector3(5.5, 2.0, 15.5), Vector3(2.2, 4.0, 2.4), mat_stone)
	_add_visual_box(parent, "GateArchLintel", Vector3(0.0, 3.65, 15.5), Vector3(9.2, 0.85, 1.8), mat_dark)
	_add_visual_box(parent, "GateBattlement", Vector3(0.0, 4.25, 15.5), Vector3(12.2, 0.45, 2.0), mat_stone)
	_add_visual_box(parent, "GateSignBeam", Vector3(0.0, 3.35, 14.5), Vector3(3.4, 0.5, 0.16), mat_wood)
	_build_banner_post(parent, "GateBannerWest", Vector3(-4.2, 0.0, 14.2), mat_iron, mat_crimson, mat_gold)
	_build_banner_post(parent, "GateBannerEast", Vector3(4.2, 0.0, 14.2), mat_iron, mat_crimson, mat_gold)
	_build_iron_lantern(parent, "GateLanternWest", Vector3(-4.2, 0.0, 17.0), mat_iron, mat_glow, lantern_lights)
	_build_iron_lantern(parent, "GateLanternEast", Vector3(4.2, 0.0, 17.0), mat_iron, mat_glow, lantern_lights)


static func _build_hedge_row(parent: Node3D, center: Vector3, length_x: float, mat_leaf: Material) -> void:
	_add_visual_box(parent, "HedgeRow", center + Vector3(0.0, 0.55, 0.0), Vector3(length_x, 1.1, 1.1), mat_leaf)


static func _build_scenic_backdrop(
	parent: Node3D,
	mat_cream: Material,
	mat_peach: Material,
	mat_terra: Material,
	mat_slate: Material,
	mat_stone: Material,
	mat_leaf_a: Material,
	mat_leaf_b: Material
) -> void:
	var backdrop: Node3D = Node3D.new()
	backdrop.name = "CapitalCityBackdrop"
	parent.add_child(backdrop)

	# Distant rooftops & spires beyond -Z and -X playable bounds
	var roof_specs: Array[Dictionary] = [
		{"pos": Vector3(-16.0, 0.0, -27.5), "size": Vector3(8.0, 6.5, 6.0), "wall": mat_cream, "roof": mat_terra},
		{"pos": Vector3(-4.0, 0.0, -29.0), "size": Vector3(9.5, 7.8, 6.5), "wall": mat_peach, "roof": mat_slate},
		{"pos": Vector3(9.0, 0.0, -28.0), "size": Vector3(8.5, 6.8, 6.0), "wall": mat_cream, "roof": mat_terra},
		{"pos": Vector3(22.0, 1.4, -27.5), "size": Vector3(7.5, 6.0, 5.5), "wall": mat_peach, "roof": mat_slate},
		{"pos": Vector3(-28.0, 0.0, -14.0), "size": Vector3(6.5, 6.2, 8.0), "wall": mat_stone, "roof": mat_terra},
		{"pos": Vector3(-28.5, 0.0, -1.0), "size": Vector3(6.5, 5.5, 8.0), "wall": mat_cream, "roof": mat_slate},
	]
	for i: int in range(roof_specs.size()):
		var spec: Dictionary = roof_specs[i]
		var pos: Vector3 = spec["pos"] as Vector3
		var sz: Vector3 = spec["size"] as Vector3
		_add_visual_box(backdrop, "DistantWall_%d" % i, pos + Vector3(0.0, sz.y * 0.5, 0.0), sz, spec["wall"] as Material)
		var r_mesh: ArrayMesh = MeshFactory.create_prism_roof(sz.x + 0.8, sz.y * 0.45, sz.z + 0.8)
		var r_mi: MeshInstance3D = MeshFactory.make_mesh_instance(r_mesh, spec["roof"] as Material, "DistantRoof_%d" % i)
		r_mi.position = pos + Vector3(0.0, sz.y, 0.0)
		backdrop.add_child(r_mi)

	# Distant cypress & oak trees along hillside
	var hill: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_box(Vector3(80.0, 4.0, 14.0)), mat_leaf_a, "DistantHillside")
	hill.position = Vector3(-4.0, 0.5, -36.0)
	backdrop.add_child(hill)

	for i: int in range(8):
		var tx: float = -26.0 + float(i) * 7.5
		var mat_t: Material = mat_leaf_a if i % 2 == 0 else mat_leaf_b
		var crown: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_cone(1.6, 4.8, 7), mat_t, "DistantCypress_%d" % i)
		crown.position = Vector3(tx, 4.5, -24.0 - float(i % 2) * 3.0)
		backdrop.add_child(crown)
