class_name MainZoneDistricts
extends RefCounted
## Modular district builders for the Main Zone capital:
## - Canal & Artisan Terrace (twin arched bridges, Blacksmith, Stitching Shop, Tradesfolk Guild)
## - Guildhall & Residential Quarter (Adventurers' Guild, Merchants' Guild, Inn + Starting Home, 3 Home plots)
## - Training Grounds & PvP Arena Ward
## - Multi-tiered Distant Capital Backdrop

const MAX_RAMP_ANGLE_DEG: float = 28.0


static func build_canal_and_artisan_terrace(
	root: Node3D,
	ground_group: Node3D,
	mats: Dictionary,
	lantern_lights: Array[OmniLight3D]
) -> void:
	var mat_plaza: Material = mats["plaza"] as Material
	var mat_plaza_trim: Material = mats["plaza_trim"] as Material
	var mat_stone_wall: Material = mats["stone_wall"] as Material
	var mat_stone_dark: Material = mats["stone_dark"] as Material
	var mat_plaster_cream: Material = mats["plaster_cream"] as Material
	var mat_plaster_peach: Material = mats["plaster_peach"] as Material
	var mat_terra: Material = mats["terracotta_roof"] as Material
	var mat_slate: Material = mats["slate_roof"] as Material
	var mat_wood: Material = mats["wood"] as Material
	var mat_wood_light: Material = mats["wood_light"] as Material
	var mat_foliage: Material = mats["foliage"] as Material
	var mat_foliage_bright: Material = mats["foliage_bright"] as Material
	var mat_vine: Material = mats["vine"] as Material
	var mat_crimson: Material = mats["banner_crimson"] as Material
	var mat_azure: Material = mats["banner_azure"] as Material
	var mat_gold: Material = mats["gold"] as Material
	var mat_iron: Material = mats["iron"] as Material
	var mat_water: Material = mats["water"] as Material
	var mat_canal_bed: Material = mats["canal_bed"] as Material
	var mat_window_glow: Material = mats["window_glow"] as Material
	var mat_lantern_glow: Material = mats["lantern_glow"] as Material
	var mat_ember_glow: Material = mats["ember_glow"] as Material

	var canal_group: Node3D = Node3D.new()
	canal_group.name = "CanalAndBridges"
	root.add_child(canal_group)

	# Shimmering blue-teal canal spanning X = +10.5 .. +16.5, Z = -23.0 .. +16.0
	add_static_box(canal_group, "CanalBed", Vector3(13.5, -1.65, -3.5), Vector3(6.2, 0.50, 39.0), mat_canal_bed)
	add_visual_box(canal_group, "CanalWater", Vector3(13.5, -0.60, -3.5), Vector3(5.8, 0.12, 39.0), mat_water, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)

	# Embankment walls
	add_static_box(canal_group, "WestEmbankment", Vector3(10.35, -0.55, -3.5), Vector3(0.5, 1.1, 39.0), mat_stone_wall)
	add_static_box(canal_group, "EastEmbankment", Vector3(16.65, 0.15, -3.5), Vector3(0.5, 2.5, 39.0), mat_stone_wall)

	# Balustrades along plaza edge (X = 10.25) leaving twin bridge openings at Z = -17.8..-14.2 and Z = -5.8..-2.2
	_build_balustrade_segment(canal_group, "WestBalustradeNorth", Vector3(10.25, 0.0, -20.2), 4.6, mat_stone_wall, mat_stone_dark)
	_build_balustrade_segment(canal_group, "WestBalustradeMid", Vector3(10.25, 0.0, -10.0), 8.2, mat_stone_wall, mat_stone_dark)
	_build_balustrade_segment(canal_group, "WestBalustradeSouth", Vector3(10.25, 0.0, 5.2), 14.6, mat_stone_wall, mat_stone_dark)

	# Balustrades along Artisan Terrace edge (X = 16.75, Y = 1.4) leaving twin bridge openings
	_build_balustrade_segment(canal_group, "EastBalustradeNorth", Vector3(16.75, 1.4, -20.2), 4.6, mat_stone_wall, mat_stone_dark)
	_build_balustrade_segment(canal_group, "EastBalustradeMid", Vector3(16.75, 1.4, -10.0), 8.2, mat_stone_wall, mat_stone_dark)
	_build_balustrade_segment(canal_group, "EastBalustradeSouth", Vector3(16.75, 1.4, 5.2), 14.6, mat_stone_wall, mat_stone_dark)

	# Raised Artisan & Canal Terrace floor: X = +16.7 .. +34.5, Z = -22.5 .. +13.0, top at Y = +1.4
	add_static_box(ground_group, "CanalTerraceGround", Vector3(25.6, 0.20, -4.75), Vector3(17.8, 2.40, 35.5), mat_plaza)
	add_visual_box(ground_group, "TerraceTrimPlaza", Vector3(25.6, 1.41, -4.75), Vector3(15.6, 0.02, 31.0), mat_plaza_trim, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)

	# Twin arched stone bridges at Z = -4.0 and Z = -16.0
	build_arched_bridge(canal_group, "ArchedBridgeSouth", Vector3(13.5, 0.0, -4.0), mat_stone_wall, mat_stone_dark, mat_vine, mat_iron, mat_lantern_glow, lantern_lights)
	build_arched_bridge(canal_group, "ArchedBridgeNorth", Vector3(13.5, 0.0, -16.0), mat_stone_wall, mat_stone_dark, mat_vine, mat_iron, mat_lantern_glow, lantern_lights)

	# Artisan Terrace landmarks & workshops (keeping (21.0, 1.4, -4.0) open for Training Dummy!)
	var terrace_group: Node3D = Node3D.new()
	terrace_group.name = "ArtisanTerraceWorkshops"
	root.add_child(terrace_group)

	# Tradesfolk Guild Hall on north-east edge (X = 28.5, Z = -18.2, Y = 1.4), leaving X = 18.2..22.8 open for Guildhall stairs
	build_townhouse(terrace_group, "TradesfolkGuildHall", Vector3(28.5, 1.4, -18.2), Vector3(8.2, 4.4, 4.8), mat_plaster_peach, mat_slate, mat_wood, mat_window_glow, mat_vine)
	build_banner_post(terrace_group, "TradesfolkBannerW", Vector3(24.8, 1.4, -15.4), mat_iron, mat_azure, mat_gold)
	build_banner_post(terrace_group, "TradesfolkBannerE", Vector3(32.2, 1.4, -15.4), mat_iron, mat_azure, mat_gold)
	_build_notice_board(terrace_group, "TradesfolkGuildBoard", Vector3(28.5, 1.4, -15.5), mat_wood, mat_plaster_cream, mat_azure)

	# Blacksmith Crafting Workshop (open-front pavilion on east side X = 28.5, Z = -9.0)
	_build_blacksmith_workshop(terrace_group, Vector3(28.5, 1.4, -9.0), mat_stone_dark, mat_stone_wall, mat_wood, mat_iron, mat_terra, mat_ember_glow, lantern_lights)

	# Tailor & Stitching Shop (open-front colorful fabric pavilion at X = 28.5, Z = +2.5)
	_build_stitching_shop(terrace_group, Vector3(28.5, 1.4, 2.5), mat_wood, mat_wood_light, mat_plaster_cream, mat_crimson, mat_azure, mat_gold)

	# Keep original Sergeant Oak banner & training pad beside (21.0, 1.4, -4.0)
	build_banner_post(terrace_group, "GuildBannerPost", Vector3(18.8, 1.4, -9.2), mat_iron, mat_crimson, mat_gold)
	_build_terrace_training_pad(terrace_group, Vector3(21.0, 1.4, -4.0), mat_wood, mat_wood_light, mat_iron, mat_stone_dark)

	# East Artisan Terrace lanterns & greenery
	var artisan_lanterns: Array[Vector3] = [
		Vector3(16.75, 1.4, -18.4),
		Vector3(16.75, 1.4, -13.6),
		Vector3(16.75, 1.4, -6.4),
		Vector3(16.75, 1.4, -1.6),
		Vector3(23.8, 1.4, -12.5),
		Vector3(24.2, 1.4, 3.0),
	]
	for idx: int in range(artisan_lanterns.size()):
		build_iron_lantern(terrace_group, "ArtisanLantern_%d" % idx, artisan_lanterns[idx], mat_iron, mat_lantern_glow, lantern_lights)

	build_plaza_tree_planter(terrace_group, "ArtisanTreeSouth", Vector3(20.5, 1.4, 7.5), mat_stone_wall, mat_wood, mat_foliage_bright)
	build_plaza_tree_planter(terrace_group, "ArtisanTreeNorth", Vector3(19.5, 1.4, -11.8), mat_stone_wall, mat_wood, mat_foliage)
	add_static_box(terrace_group, "TerraceSouthParapet", Vector3(25.6, 1.85, 12.6), Vector3(17.6, 0.90, 0.6), mat_stone_wall)


static func build_guildhall_and_residential_quarter(
	root: Node3D,
	ground_group: Node3D,
	mats: Dictionary,
	lantern_lights: Array[OmniLight3D]
) -> void:
	var mat_plaza: Material = mats["plaza"] as Material
	var mat_plaza_trim: Material = mats["plaza_trim"] as Material
	var mat_cobble: Material = mats["cobble_road"] as Material
	var mat_stone_wall: Material = mats["stone_wall"] as Material
	var mat_stone_dark: Material = mats["stone_dark"] as Material
	var mat_plaster_cream: Material = mats["plaster_cream"] as Material
	var mat_plaster_peach: Material = mats["plaster_peach"] as Material
	var mat_terra: Material = mats["terracotta_roof"] as Material
	var mat_slate: Material = mats["slate_roof"] as Material
	var mat_wood: Material = mats["wood"] as Material
	var mat_wood_light: Material = mats["wood_light"] as Material
	var mat_foliage: Material = mats["foliage"] as Material
	var mat_foliage_bright: Material = mats["foliage_bright"] as Material
	var mat_vine: Material = mats["vine"] as Material
	var mat_crimson: Material = mats["banner_crimson"] as Material
	var mat_azure: Material = mats["banner_azure"] as Material
	var mat_gold: Material = mats["gold"] as Material
	var mat_iron: Material = mats["iron"] as Material
	var mat_window_glow: Material = mats["window_glow"] as Material
	var mat_lantern_glow: Material = mats["lantern_glow"] as Material

	# North Upper Terrace: X = -18.0 .. +24.0, Z = -46.0 .. -22.5, top at Y = 2.4
	add_static_box(ground_group, "GuildhallQuarterGround", Vector3(3.0, 1.0, -34.25), Vector3(42.0, 2.80, 23.5), mat_plaza)
	add_visual_box(ground_group, "GuildhallUpperAvenue", Vector3(1.5, 2.415, -26.5), Vector3(34.0, 0.03, 5.5), mat_cobble, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	add_visual_box(ground_group, "ResidentialLane", Vector3(1.0, 2.415, -35.8), Vector3(33.0, 0.03, 3.6), mat_plaza_trim, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)

	# 1. Central Grand Plaza Stairway/Ramp: X = -2.8 .. +2.8, Z = -15.5 (Y=0) -> Z = -22.5 (Y=2.4) [~18.9 deg]
	_build_z_ramp_with_steps(ground_group, "GrandPlazaStairs", Vector3(0.0, 0.0, -15.5), Vector3(0.0, 2.4, -22.5), 5.6, 10, mat_stone_wall, mat_stone_dark)
	# 2. East Artisan-to-Guildhall Stairway/Ramp: X = +18.2 .. +22.8, Z = -18.5 (Y=1.4) -> Z = -22.5 (Y=2.4) [~14.0 deg]
	_build_z_ramp_with_steps(ground_group, "ArtisanToGuildhallStairs", Vector3(20.5, 1.4, -18.5), Vector3(20.5, 2.4, -22.5), 4.6, 5, mat_stone_wall, mat_stone_dark)

	# Retaining terrace balustrades along Z = -22.5 outside the two ramp mouths
	_build_x_balustrade(ground_group, "GuildRetainWest", Vector3(-10.4, 2.4, -22.5), 15.0, mat_stone_wall, mat_stone_dark)
	_build_x_balustrade(ground_group, "GuildRetainMid", Vector3(10.5, 2.4, -22.5), 15.2, mat_stone_wall, mat_stone_dark)
	# Canal culvert stone arch under Guildhall retaining wall at X = 13.5, Z = -22.5
	add_visual_box(ground_group, "CanalCulvertArch", Vector3(13.5, 1.15, -22.4), Vector3(6.2, 2.3, 0.8), mat_stone_dark)

	var guild_group: Node3D = Node3D.new()
	guild_group.name = "GuildhallAndResidentialQuarter"
	root.add_child(guild_group)

	# Real Estate / Property Office (west side of guild terrace, X = -15.4, Z = -31.0)
	build_townhouse(guild_group, "PropertyOffice", Vector3(-15.4, 2.4, -31.0), Vector3(4.2, 3.8, 4.6), mat_plaster_cream, mat_terra, mat_wood, mat_window_glow, mat_vine)

	# Adventurers' Guild Hall (X = -8.5, Z = -31.0; clear 3.8m walkway at X = -4.9..-1.1)
	build_townhouse(guild_group, "AdventurersGuildHall", Vector3(-8.5, 2.4, -31.0), Vector3(7.2, 4.8, 5.0), mat_stone_wall, mat_terra, mat_wood, mat_window_glow, mat_vine)
	build_banner_post(guild_group, "AdventurersGuildBannerW", Vector3(-11.8, 2.4, -28.0), mat_iron, mat_crimson, mat_gold)
	build_banner_post(guild_group, "AdventurersGuildBannerE", Vector3(-5.2, 2.4, -28.0), mat_iron, mat_crimson, mat_gold)
	_build_notice_board(guild_group, "AdventurersGuildBoard", Vector3(-8.5, 2.4, -27.8), mat_wood, mat_plaster_cream, mat_crimson)

	# Merchants' Guild Hall (X = +2.5, Z = -31.0; clear 3.8m walkway at X = +6.1..+9.9)
	build_townhouse(guild_group, "MerchantsGuildHall", Vector3(2.5, 2.4, -31.0), Vector3(7.2, 4.8, 5.0), mat_plaster_cream, mat_slate, mat_wood, mat_window_glow, mat_vine)
	build_banner_post(guild_group, "MerchantsGuildBannerW", Vector3(-0.8, 2.4, -28.0), mat_iron, mat_gold, mat_crimson)
	build_banner_post(guild_group, "MerchantsGuildBannerE", Vector3(5.8, 2.4, -28.0), mat_iron, mat_gold, mat_crimson)
	_build_notice_board(guild_group, "MerchantsGuildBoard", Vector3(2.5, 2.4, -27.8), mat_wood, mat_plaster_cream, mat_gold)

	# Cozy Inn & Tavern with physical entrance to player's Starting Home above the inn (X = +13.5, Z = -30.8)
	build_townhouse(guild_group, "CozyInnAndStartingHome", Vector3(13.5, 2.4, -30.8), Vector3(7.2, 5.0, 5.0), mat_plaster_peach, mat_terra, mat_wood, mat_window_glow, mat_vine)
	# Tavern porch & outdoor dining table
	add_visual_box(guild_group, "InnSignBracket", Vector3(13.5, 4.3, -27.9), Vector3(0.14, 0.14, 0.9), mat_iron)
	add_visual_box(guild_group, "InnSignBoard", Vector3(13.5, 3.9, -27.6), Vector3(1.3, 0.7, 0.14), mat_wood_light)
	add_static_box(guild_group, "InnPorchTable", Vector3(17.8, 2.75, -28.8), Vector3(1.3, 0.70, 0.9), mat_wood)

	# 3 Physical Purchasable Homes along North Residential Lane (Z = -41.5, clear walkways at X = -5.0 and X = +7.0)
	_build_home_plot(guild_group, "HomePlot_Cottage", Vector3(-12.0, 2.4, -41.5), Vector3(5.8, 3.6, 4.4), mat_plaster_cream, mat_terra, mat_wood, mat_wood_light, mat_window_glow, mat_vine, mat_foliage_bright, mat_stone_wall, "cottage")
	_build_home_plot(guild_group, "HomePlot_Townhouse", Vector3(0.5, 2.4, -41.5), Vector3(6.6, 4.8, 4.6), mat_plaster_peach, mat_slate, mat_wood, mat_wood_light, mat_window_glow, mat_vine, mat_foliage, mat_stone_wall, "townhouse")
	_build_home_plot(guild_group, "HomePlot_Manor", Vector3(14.0, 2.4, -41.5), Vector3(8.2, 5.4, 5.0), mat_stone_wall, mat_slate, mat_wood, mat_wood_light, mat_window_glow, mat_vine, mat_foliage_bright, mat_gold, "manor")

	# Lanterns & trees across Guildhall & Residential Quarter
	var guild_lanterns: Array[Vector3] = [
		Vector3(-3.2, 0.0, -15.2),
		Vector3(3.2, 0.0, -15.2),
		Vector3(-3.2, 2.4, -22.8),
		Vector3(3.2, 2.4, -22.8),
		Vector3(17.8, 1.4, -18.2),
		Vector3(-14.5, 2.4, -25.0),
		Vector3(7.6, 2.4, -26.2),
		Vector3(-6.2, 2.4, -35.8),
		Vector3(7.2, 2.4, -35.8),
	]
	for idx: int in range(guild_lanterns.size()):
		build_iron_lantern(guild_group, "GuildLantern_%d" % idx, guild_lanterns[idx], mat_iron, mat_lantern_glow, lantern_lights)

	build_plaza_tree_planter(guild_group, "GuildTreePlaza", Vector3(-5.0, 2.4, -24.5), mat_stone_wall, mat_wood, mat_foliage_bright)
	build_plaza_tree_planter(guild_group, "GuildTreeEast", Vector3(17.6, 2.4, -25.5), mat_stone_wall, mat_wood, mat_foliage)


static func build_training_and_pvp_ward(
	root: Node3D,
	ground_group: Node3D,
	mats: Dictionary,
	lantern_lights: Array[OmniLight3D]
) -> void:
	var mat_plaza: Material = mats["plaza"] as Material
	var mat_plaza_trim: Material = mats["plaza_trim"] as Material
	var mat_cobble: Material = mats["cobble_road"] as Material
	var mat_stone_wall: Material = mats["stone_wall"] as Material
	var mat_stone_dark: Material = mats["stone_dark"] as Material
	var mat_plaster_cream: Material = mats["plaster_cream"] as Material
	var mat_terra: Material = mats["terracotta_roof"] as Material
	var mat_wood: Material = mats["wood"] as Material
	var mat_wood_light: Material = mats["wood_light"] as Material
	var mat_foliage: Material = mats["foliage"] as Material
	var mat_foliage_bright: Material = mats["foliage_bright"] as Material
	var mat_vine: Material = mats["vine"] as Material
	var mat_crimson: Material = mats["banner_crimson"] as Material
	var mat_azure: Material = mats["banner_azure"] as Material
	var mat_gold: Material = mats["gold"] as Material
	var mat_iron: Material = mats["iron"] as Material
	var mat_window_glow: Material = mats["window_glow"] as Material
	var mat_lantern_glow: Material = mats["lantern_glow"] as Material
	var mat_ember_glow: Material = mats["ember_glow"] as Material

	# West wing continuous floor at Y = 0.0: X = -47.5 .. -16.0, Z = -20.5 .. +13.5
	add_static_box(ground_group, "WestWardGround", Vector3(-31.75, -0.30, -3.5), Vector3(31.5, 0.60, 34.0), mat_plaza)

	var ward_group: Node3D = Node3D.new()
	ward_group.name = "TrainingAndPvPWard"
	root.add_child(ward_group)

	# --- 1. Training Grounds (X = -32..-17, Z = -18..-2) ---
	add_visual_box(ward_group, "TrainingYardPaving", Vector3(-24.5, 0.015, -10.0), Vector3(14.0, 0.03, 15.0), mat_cobble, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	# Armory shed along -Z edge (Z = -18.5) so camera sees full yard
	build_townhouse(ward_group, "TrainingArmory", Vector3(-24.5, 0.0, -18.8), Vector3(7.4, 3.8, 3.6), mat_stone_wall, mat_terra, mat_wood, mat_window_glow, mat_vine)

	# Weapon rack, practice target sign, and sandbags inside Training Grounds
	add_static_box(ward_group, "WestWeaponRack", Vector3(-20.2, 0.65, -15.0), Vector3(2.0, 1.3, 0.55), mat_wood)
	add_visual_box(ward_group, "RackBladeA", Vector3(-20.6, 0.95, -14.8), Vector3(0.08, 0.95, 0.08), mat_iron)
	add_visual_box(ward_group, "RackSpearB", Vector3(-19.8, 1.05, -14.8), Vector3(0.08, 1.25, 0.08), mat_wood_light)

	# Practice Target Sign
	add_static_box(ward_group, "TargetSignPost", Vector3(-28.8, 0.70, -14.8), Vector3(0.22, 1.4, 0.22), mat_wood)
	add_visual_box(ward_group, "TargetSignBoard", Vector3(-28.8, 1.25, -14.6), Vector3(1.1, 0.9, 0.14), mat_wood_light)
	add_visual_box(ward_group, "TargetBullseye", Vector3(-28.8, 1.25, -14.5), Vector3(0.55, 0.55, 0.08), mat_crimson)

	# Training pad rings under dummy positions (-22.5, 0, -8.5) and (-22.5, 0, -13.5)
	for d_idx: int in range(2):
		var dz: float = -8.5 if d_idx == 0 else -13.5
		var pad: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_cylinder(1.4, 1.5, 0.04, 12), mat_stone_dark, "WestTrainingPad_%d" % d_idx, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		pad.position = Vector3(-22.5, 0.02, dz)
		ward_group.add_child(pad)

	# Practice-enemy stone ring at (-27.5, 0.0, -11.0)
	var spar_pad: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_cylinder(1.8, 1.9, 0.04, 14), mat_plaza_trim, "SparringPad", GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	spar_pad.position = Vector3(-27.5, 0.02, -11.0)
	ward_group.add_child(spar_pad)

	# Low perimeter railing separating Training Grounds south edge while keeping wide street at Z = -2..-6 open
	add_static_box(ward_group, "TrainingSouthRail", Vector3(-25.5, 0.38, -1.6), Vector3(12.0, 0.76, 0.35), mat_wood)
	build_iron_lantern(ward_group, "TrainingLanternE", Vector3(-17.8, 0.0, -14.5), mat_iron, mat_lantern_glow, lantern_lights)
	build_iron_lantern(ward_group, "TrainingLanternW", Vector3(-31.2, 0.0, -14.5), mat_iron, mat_lantern_glow, lantern_lights)

	# --- 2. PvP Arena (X = -46..-33, Z = -16..+8) ---
	var arena_center: Vector3 = Vector3(-39.5, 0.0, -4.0)
	var arena_ring: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_cylinder(5.9, 6.1, 0.05, 24), mat_stone_dark, "PvPArenaFloorRing", GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	arena_ring.position = arena_center + Vector3(0.0, 0.025, 0.0)
	ward_group.add_child(arena_ring)

	var arena_inner: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_cylinder(4.2, 4.2, 0.06, 20), mat_plaza_trim, "PvPArenaInnerCircle", GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	arena_inner.position = arena_center + Vector3(0.0, 0.03, 0.0)
	ward_group.add_child(arena_inner)

	var arena_emblem: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_cylinder(1.2, 1.2, 0.07, 12), mat_crimson, "PvPArenaCenterCrest", GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	arena_emblem.position = arena_center + Vector3(0.0, 0.035, 0.0)
	ward_group.add_child(arena_emblem)

	# 12-segment walled circular stone arena, leaving East entrance (angle ~ 0 deg, X = -33.5, Z = -4.0) wide open!
	# North/West walls are taller (2.0m) while South/East foreground walls are low curbs (0.65m) for isometric visibility!
	var seg_count: int = 12
	var ring_radius: float = 6.2
	for i: int in range(seg_count):
		var angle: float = float(i) * (TAU / float(seg_count))
		# Skip segment 0 (due East archway entrance at +X, Z = -4.0)
		if i == 0:
			continue
		var sx: float = arena_center.x + cos(angle) * ring_radius
		var sz: float = arena_center.z + sin(angle) * ring_radius
		var is_back_arc: bool = (cos(angle) < 0.15 and sin(angle) < 0.25)
		var wall_h: float = 2.1 if is_back_arc else 0.70
		var body: StaticBody3D = StaticBody3D.new()
		body.name = "ArenaWall_%d" % i
		body.position = Vector3(sx, wall_h * 0.5, sz)
		body.rotation.y = -angle
		body.collision_layer = Terms.LAYER_WORLD
		body.collision_mask = 0
		ward_group.add_child(body)

		var col_shape: BoxShape3D = BoxShape3D.new()
		col_shape.size = Vector3(0.75, wall_h, 3.15)
		var col: CollisionShape3D = CollisionShape3D.new()
		col.shape = col_shape
		body.add_child(col)

		var wall_mi: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_box(col_shape.size), mat_stone_wall, "Mesh")
		body.add_child(wall_mi)

	# Clear Stone Archway Entrance at X = -33.3, Z = -4.0
	add_static_box(ward_group, "ArenaArchPillarN", Vector3(-33.3, 1.5, -6.2), Vector3(1.1, 3.0, 1.1), mat_stone_dark)
	add_static_box(ward_group, "ArenaArchPillarS", Vector3(-33.3, 1.5, -1.8), Vector3(1.1, 3.0, 1.1), mat_stone_dark)
	add_visual_box(ward_group, "ArenaArchLintel", Vector3(-33.3, 3.1, -4.0), Vector3(1.2, 0.75, 5.6), mat_stone_wall)

	# Heraldic banners & 4 lantern braziers around PvP Arena
	build_banner_post(ward_group, "ArenaBannerNW", Vector3(-43.8, 0.0, -9.2), mat_iron, mat_crimson, mat_gold)
	build_banner_post(ward_group, "ArenaBannerNE", Vector3(-35.2, 0.0, -9.2), mat_iron, mat_azure, mat_gold)
	build_banner_post(ward_group, "ArenaBannerSW", Vector3(-43.8, 0.0, 1.2), mat_iron, mat_gold, mat_crimson)
	build_banner_post(ward_group, "ArenaBannerSE", Vector3(-35.2, 0.0, 1.2), mat_iron, mat_foliage_bright, mat_gold)

	var brazier_offsets: Array[Vector3] = [
		Vector3(-4.5, 0.0, -4.5),
		Vector3(4.5, 0.0, -4.5),
		Vector3(-4.5, 0.0, 4.5),
		Vector3(4.5, 0.0, 4.5),
	]
	for idx: int in range(brazier_offsets.size()):
		_build_lantern_brazier(ward_group, "ArenaBrazier_%d" % idx, arena_center + brazier_offsets[idx], mat_stone_dark, mat_iron, mat_ember_glow, lantern_lights)

	build_plaza_tree_planter(ward_group, "WestWardTreeSW", Vector3(-28.5, 0.0, 5.5), mat_stone_wall, mat_wood, mat_foliage_bright)
	build_plaza_tree_planter(ward_group, "WestWardTreeGate", Vector3(-19.5, 0.0, 6.0), mat_stone_wall, mat_wood, mat_foliage)


static func build_capital_backdrop(
	root: Node3D,
	mats: Dictionary
) -> void:
	var mat_cream: Material = mats["plaster_cream"] as Material
	var mat_peach: Material = mats["plaster_peach"] as Material
	var mat_terra: Material = mats["terracotta_roof"] as Material
	var mat_slate: Material = mats["slate_roof"] as Material
	var mat_stone: Material = mats["stone_wall"] as Material
	var mat_stone_dark: Material = mats["stone_dark"] as Material
	var mat_leaf_a: Material = mats["foliage"] as Material
	var mat_leaf_b: Material = mats["foliage_bright"] as Material
	var mat_gold: Material = mats["gold"] as Material

	var backdrop: Node3D = Node3D.new()
	backdrop.name = "CapitalCityBackdrop"
	root.add_child(backdrop)

	# Multi-tiered distant rooftops & spires beyond north (-Z < -47) and west (-X < -49) outer walls
	var roof_specs: Array[Dictionary] = [
		{"pos": Vector3(-34.0, 2.4, -54.0), "size": Vector3(9.0, 7.5, 6.5), "wall": mat_cream, "roof": mat_terra, "spire": false},
		{"pos": Vector3(-20.0, 2.4, -56.0), "size": Vector3(10.0, 9.0, 7.0), "wall": mat_peach, "roof": mat_slate, "spire": true},
		{"pos": Vector3(-5.0, 2.4, -57.5), "size": Vector3(11.0, 10.5, 7.2), "wall": mat_stone, "roof": mat_terra, "spire": true},
		{"pos": Vector3(10.0, 2.4, -55.0), "size": Vector3(9.5, 8.2, 6.5), "wall": mat_cream, "roof": mat_slate, "spire": false},
		{"pos": Vector3(24.0, 2.4, -54.0), "size": Vector3(8.5, 7.2, 6.0), "wall": mat_peach, "roof": mat_terra, "spire": true},
		{"pos": Vector3(-54.0, 0.0, -28.0), "size": Vector3(7.0, 7.0, 9.0), "wall": mat_stone, "roof": mat_terra, "spire": false},
		{"pos": Vector3(-54.5, 0.0, -12.0), "size": Vector3(7.0, 6.5, 9.0), "wall": mat_cream, "roof": mat_slate, "spire": true},
		{"pos": Vector3(-53.5, 0.0, 4.0), "size": Vector3(6.5, 5.8, 8.0), "wall": mat_peach, "roof": mat_terra, "spire": false},
	]
	for i: int in range(roof_specs.size()):
		var spec: Dictionary = roof_specs[i]
		var pos: Vector3 = spec["pos"] as Vector3
		var sz: Vector3 = spec["size"] as Vector3
		add_visual_box(backdrop, "DistantWall_%d" % i, pos + Vector3(0.0, sz.y * 0.5, 0.0), sz, spec["wall"] as Material)
		var r_mesh: ArrayMesh = MeshFactory.create_prism_roof(sz.x + 0.8, sz.y * 0.42, sz.z + 0.8)
		var r_mi: MeshInstance3D = MeshFactory.make_mesh_instance(r_mesh, spec["roof"] as Material, "DistantRoof_%d" % i)
		r_mi.position = pos + Vector3(0.0, sz.y, 0.0)
		backdrop.add_child(r_mi)
		if bool(spec["spire"]):
			var spire: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_cone(1.2, 4.2, 6), spec["roof"] as Material, "DistantSpire_%d" % i)
			spire.position = pos + Vector3(0.0, sz.y + sz.y * 0.42 + 1.8, 0.0)
			backdrop.add_child(spire)
			var finial: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_sphere(0.32, 6, 4), mat_gold, "SpireFinial_%d" % i)
			finial.position = spire.position + Vector3(0.0, 2.2, 0.0)
			backdrop.add_child(finial)

	# Distant Roman/medieval aqueduct arches crossing the north-east skyline (X = +10..+42, Z = -50)
	for a_idx: int in range(5):
		var ax: float = 12.0 + float(a_idx) * 6.5
		add_visual_box(backdrop, "AqueductPier_%d" % a_idx, Vector3(ax, 5.0, -50.0), Vector3(1.6, 10.0, 1.8), mat_stone_dark)
	add_visual_box(backdrop, "AqueductSpan", Vector3(25.0, 9.8, -50.0), Vector3(29.0, 1.4, 1.9), mat_stone)

	# Lush hillside & cypress silhouette line beyond outer bounds
	var hill: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_box(Vector3(110.0, 5.0, 16.0)), mat_leaf_a, "DistantHillside")
	hill.position = Vector3(-8.0, 1.0, -64.0)
	backdrop.add_child(hill)

	for i: int in range(12):
		var tx: float = -46.0 + float(i) * 7.8
		var mat_t: Material = mat_leaf_a if i % 2 == 0 else mat_leaf_b
		var crown: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_cone(1.8, 5.4, 7), mat_t, "DistantCypress_%d" % i)
		crown.position = Vector3(tx, 5.8, -48.5 - float(i % 3) * 2.5)
		backdrop.add_child(crown)


# ---------------------------------------------------------------------------
# Reusable Geometry & Prop Helpers
# ---------------------------------------------------------------------------

static func add_static_box(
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


static func add_visual_box(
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


static func add_sloped_ramp(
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


static func _build_z_ramp_with_steps(
	parent: Node3D,
	node_name: String,
	start_pos: Vector3,
	end_pos: Vector3,
	width_x: float,
	step_count: int,
	mat_step: Material,
	mat_trim: Material
) -> void:
	var container: Node3D = Node3D.new()
	container.name = node_name
	parent.add_child(container)

	var dz: float = end_pos.z - start_pos.z
	var dy: float = end_pos.y - start_pos.y
	var horiz: float = absf(dz)
	var length: float = sqrt(horiz * horiz + dy * dy)
	# Positive rotation around X tilts the -Z side upward (+Y) when dz < 0
	var angle_x: float = atan2(dy, horiz) if dz < 0.0 else -atan2(dy, horiz)
	var mid: Vector3 = (start_pos + end_pos) * 0.5
	var thickness: float = 0.50

	var body: StaticBody3D = StaticBody3D.new()
	body.name = "RampCollision"
	body.position = mid + Vector3(0.0, -thickness * 0.5 * cos(angle_x), 0.0)
	body.rotation.x = angle_x
	body.collision_layer = Terms.LAYER_WORLD
	body.collision_mask = 0
	container.add_child(body)

	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(width_x, thickness, length + 0.20)
	var col: CollisionShape3D = CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)

	var ramp_mi: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_box(shape.size), mat_step, "RampBase")
	body.add_child(ramp_mi)

	# Visual stone steps laid flush along the slope
	for i: int in range(step_count):
		var t: float = (float(i) + 0.5) / float(step_count)
		var step_pos: Vector3 = start_pos.lerp(end_pos, t)
		add_visual_box(container, "Step_%d" % i, step_pos + Vector3(0.0, -0.05, 0.0), Vector3(width_x - 0.3, 0.12, horiz / float(step_count)), mat_trim)

	# Side stair cheek walls
	var cheek_h: float = 0.72
	for side: float in [-1.0, 1.0]:
		add_static_box(container, "StairCheek_%s" % ("W" if side < 0.0 else "E"), mid + Vector3(side * (width_x * 0.5 + 0.22), cheek_h * 0.5, 0.0), Vector3(0.42, cheek_h + absf(dy), horiz + 0.3), mat_trim)


static func build_arched_bridge(
	parent: Node3D,
	node_name: String,
	center: Vector3,
	mat_stone: Material,
	mat_dark: Material,
	mat_vine: Material,
	mat_iron: Material,
	mat_glow: Material,
	lantern_lights: Array[OmniLight3D]
) -> void:
	var bridge: Node3D = Node3D.new()
	bridge.name = node_name
	bridge.position = center
	parent.add_child(bridge)

	# West ramp: X = -4.7 .. 0.0, Y rises 0.0 -> 1.65 (angle ~ 19.3 deg <= 28 deg)
	add_sloped_ramp(bridge, "WestBridgeRamp", Vector3(-4.7, 0.0, 0.0), Vector3(0.0, 1.65, 0.0), 3.6, mat_stone)
	add_static_box(bridge, "BridgeCrown", Vector3(0.2, 1.45, 0.0), Vector3(1.2, 0.40, 3.6), mat_stone)
	add_sloped_ramp(bridge, "EastBridgeRamp", Vector3(0.0, 1.65, 0.0), Vector3(4.1, 1.40, 0.0), 3.6, mat_stone)

	add_visual_box(bridge, "BridgePierWest", Vector3(-2.8, 0.1, 0.0), Vector3(0.9, 2.2, 3.8), mat_dark)
	add_visual_box(bridge, "BridgePierEast", Vector3(2.8, 0.2, 0.0), Vector3(0.9, 2.4, 3.8), mat_dark)
	add_static_box(bridge, "BridgeRailNorth", Vector3(0.0, 1.75, -1.75), Vector3(7.6, 0.65, 0.26), mat_dark)
	add_static_box(bridge, "BridgeRailSouth", Vector3(0.0, 1.75, 1.75), Vector3(7.6, 0.65, 0.26), mat_dark)

	add_visual_box(bridge, "BridgeVineN", Vector3(0.0, 1.20, -1.90), Vector3(2.4, 0.85, 0.12), mat_vine)
	add_visual_box(bridge, "BridgeVineS", Vector3(0.5, 1.15, 1.90), Vector3(2.2, 0.90, 0.12), mat_vine)
	build_iron_lantern(bridge, "BridgeLantern", Vector3(0.0, 2.0, -1.75), mat_iron, mat_glow, lantern_lights)


static func build_townhouse(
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

	add_static_box(house, "Body", Vector3(0.0, size.y * 0.5, 0.0), size, mat_wall)

	var roof_mesh: ArrayMesh = MeshFactory.create_prism_roof(size.x + 0.6, size.y * 0.48, size.z + 0.6)
	var roof: MeshInstance3D = MeshFactory.make_mesh_instance(roof_mesh, mat_roof, "Roof")
	roof.position = Vector3(0.0, size.y, 0.0)
	house.add_child(roof)

	add_visual_box(house, "TimberBeam", Vector3(0.0, size.y * 0.52, size.z * 0.5 + 0.03), Vector3(size.x + 0.08, 0.18, 0.10), mat_wood)
	add_visual_box(house, "Door", Vector3(0.0, 0.95, size.z * 0.5 + 0.04), Vector3(1.15, 1.9, 0.12), mat_wood)

	for x_off: float in [-size.x * 0.28, size.x * 0.28]:
		add_visual_box(house, "WindowUpper", Vector3(x_off, size.y * 0.72, size.z * 0.5 + 0.05), Vector3(0.75, 0.95, 0.08), mat_window, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		var arch: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_cylinder(0.37, 0.37, 0.08, 8), mat_window, "WindowArch", GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		arch.position = Vector3(x_off, size.y * 0.72 + 0.46, size.z * 0.5 + 0.05)
		arch.rotation.x = PI * 0.5
		house.add_child(arch)

	add_visual_box(house, "IvyLeft", Vector3(-size.x * 0.40, size.y * 0.62, size.z * 0.5 + 0.08), Vector3(0.75, 1.6, 0.12), mat_vine)
	add_visual_box(house, "IvyRight", Vector3(size.x * 0.36, size.y * 0.78, size.z * 0.5 + 0.08), Vector3(0.65, 1.1, 0.12), mat_vine)


static func build_iron_lantern(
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


static func build_plaza_tree_planter(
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


static func build_banner_post(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	mat_iron: Material,
	mat_cloth: Material,
	mat_gold: Material
) -> void:
	var b: Node3D = Node3D.new()
	b.name = node_name
	b.position = pos
	parent.add_child(b)

	add_visual_box(b, "Pole", Vector3(0.0, 1.4, 0.0), Vector3(0.12, 2.8, 0.12), mat_iron)
	add_visual_box(b, "Crossbar", Vector3(0.45, 2.6, 0.0), Vector3(0.95, 0.08, 0.08), mat_iron)
	add_visual_box(b, "Cloth", Vector3(0.48, 1.95, 0.0), Vector3(0.75, 1.2, 0.04), mat_cloth)
	add_visual_box(b, "Emblem", Vector3(0.48, 2.0, 0.03), Vector3(0.24, 0.34, 0.04), mat_gold)


static func _build_balustrade_segment(
	parent: Node3D,
	node_name: String,
	center: Vector3,
	length_z: float,
	mat_stone: Material,
	mat_cap: Material
) -> void:
	add_static_box(parent, node_name + "_Wall", center + Vector3(0.0, 0.45, 0.0), Vector3(0.36, 0.90, length_z), mat_stone)
	add_visual_box(parent, node_name + "_Cap", center + Vector3(0.0, 0.94, 0.0), Vector3(0.46, 0.12, length_z + 0.1), mat_cap)


static func _build_x_balustrade(
	parent: Node3D,
	node_name: String,
	center: Vector3,
	length_x: float,
	mat_stone: Material,
	mat_cap: Material
) -> void:
	add_static_box(parent, node_name + "_Wall", center + Vector3(0.0, 0.42, 0.0), Vector3(length_x, 0.84, 0.38), mat_stone)
	add_visual_box(parent, node_name + "_Cap", center + Vector3(0.0, 0.88, 0.0), Vector3(length_x + 0.1, 0.12, 0.48), mat_cap)


static func _build_terrace_training_pad(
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

	add_static_box(tg, "WeaponRack", Vector3(2.4, 0.65, -2.5), Vector3(0.5, 1.3, 1.8), mat_wood)
	add_visual_box(tg, "PracticeSwordA", Vector3(2.3, 0.95, -2.9), Vector3(0.08, 0.95, 0.08), mat_iron)
	add_visual_box(tg, "PracticeSwordB", Vector3(2.3, 0.95, -2.1), Vector3(0.08, 0.95, 0.08), mat_wood_light)

	var pad: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_cylinder(1.5, 1.6, 0.04, 12), mat_stone, "TrainingPad", GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	pad.position = Vector3(0.0, 0.02, 0.0)
	tg.add_child(pad)


static func _build_blacksmith_workshop(
	parent: Node3D,
	pos: Vector3,
	mat_stone_dark: Material,
	mat_stone_wall: Material,
	mat_wood: Material,
	mat_iron: Material,
	mat_roof: Material,
	mat_ember_glow: Material,
	lantern_lights: Array[OmniLight3D]
) -> void:
	var shop: Node3D = Node3D.new()
	shop.name = "BlacksmithWorkshop"
	shop.position = pos
	parent.add_child(shop)

	# Stone hearth & chimney on -Z side (keeps +X/+Z foreground clear)
	add_static_box(shop, "ForgeHearth", Vector3(0.0, 0.9, -1.8), Vector3(3.6, 1.8, 1.4), mat_stone_dark)
	add_static_box(shop, "ForgeChimney", Vector3(0.8, 2.7, -1.9), Vector3(1.2, 2.2, 1.2), mat_stone_wall)
	add_visual_box(shop, "ForgeEmbers", Vector3(0.0, 0.85, -1.1), Vector3(1.2, 0.45, 0.35), mat_ember_glow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)

	# Glowing forge OmniLight3D
	var forge_light: OmniLight3D = OmniLight3D.new()
	forge_light.name = "ForgeLight"
	forge_light.position = Vector3(0.0, 1.4, -0.7)
	forge_light.light_color = Color(1.0, 0.56, 0.22)
	forge_light.light_energy = 1.6
	forge_light.omni_range = 7.5
	forge_light.shadow_enabled = false
	shop.add_child(forge_light)
	lantern_lights.append(forge_light)

	# Open timber awning over forge & anvil
	for x_p: float in [-1.8, 1.8]:
		add_visual_box(shop, "PostFront", Vector3(x_p, 1.35, 1.4), Vector3(0.16, 2.7, 0.16), mat_wood)
	var canopy: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_prism_roof(4.4, 1.1, 3.8), mat_roof, "WorkshopRoof")
	canopy.position = Vector3(0.0, 2.7, -0.2)
	shop.add_child(canopy)

	# Glowing Anvil at (-1.0, 0.0, 0.5) -> world (27.5, 1.4, -8.5)
	add_static_box(shop, "AnvilBlock", Vector3(-1.0, 0.30, 0.5), Vector3(0.8, 0.60, 0.8), mat_wood)
	add_visual_box(shop, "AnvilBody", Vector3(-1.0, 0.78, 0.5), Vector3(0.75, 0.32, 0.42), mat_iron)
	add_visual_box(shop, "AnvilHotBar", Vector3(-1.0, 0.96, 0.5), Vector3(0.32, 0.08, 0.12), mat_ember_glow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)


static func _build_stitching_shop(
	parent: Node3D,
	pos: Vector3,
	mat_wood: Material,
	mat_wood_light: Material,
	mat_cream: Material,
	mat_crimson: Material,
	mat_azure: Material,
	mat_gold: Material
) -> void:
	var shop: Node3D = Node3D.new()
	shop.name = "TailorAndStitchingShop"
	shop.position = pos
	parent.add_child(shop)

	# Counter at (-1.0, 0.5, 0.0) -> world (27.5, 1.4, 2.5)
	add_static_box(shop, "StitchCounter", Vector3(-1.0, 0.48, 0.0), Vector3(1.1, 0.96, 3.2), mat_wood)
	for z_p: float in [-1.5, 1.5]:
		add_visual_box(shop, "PostW", Vector3(-1.5, 1.35, z_p), Vector3(0.14, 2.7, 0.14), mat_wood)
		add_visual_box(shop, "PostE", Vector3(1.3, 1.35, z_p), Vector3(0.14, 2.7, 0.14), mat_wood)

	# Colorful striped tailor canopy
	var stripes: Array[Material] = [mat_azure, mat_cream, mat_crimson, mat_cream, mat_gold]
	for i: int in range(5):
		var z_off: float = -1.4 + float(i) * 0.70
		add_visual_box(shop, "TailorStripe_%d" % i, Vector3(-0.1, 2.7, z_off), Vector3(3.2, 0.12, 0.68), stripes[i])

	# Colorful fabric bolts on table & sewing mannequin
	var bolt_mats: Array[Material] = [mat_crimson, mat_azure, mat_gold]
	for i: int in range(3):
		var bolt: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_cylinder(0.16, 0.16, 0.72, 8), bolt_mats[i], "FabricBolt_%d" % i)
		bolt.position = Vector3(-1.0, 1.12, -0.9 + float(i) * 0.55)
		bolt.rotation.x = PI * 0.5
		shop.add_child(bolt)

	# Dress mannequin beside counter
	var stand: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_cylinder(0.08, 0.22, 0.9, 6), mat_wood_light, "MannequinStand")
	stand.position = Vector3(0.6, 0.45, -0.8)
	shop.add_child(stand)
	var bust: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_capsule(0.22, 0.52, 8, 4), mat_crimson, "MannequinTunic")
	bust.position = Vector3(0.6, 1.18, -0.8)
	shop.add_child(bust)


static func _build_notice_board(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	mat_wood: Material,
	mat_paper: Material,
	mat_accent: Material
) -> void:
	var board: Node3D = Node3D.new()
	board.name = node_name
	board.position = pos
	parent.add_child(board)

	add_static_box(board, "BoardFrame", Vector3(0.0, 1.05, 0.0), Vector3(1.8, 1.25, 0.18), mat_wood)
	add_visual_box(board, "BoardPostL", Vector3(-0.78, 0.55, 0.0), Vector3(0.16, 1.1, 0.16), mat_wood)
	add_visual_box(board, "BoardPostR", Vector3(0.78, 0.55, 0.0), Vector3(0.16, 1.1, 0.16), mat_wood)
	add_visual_box(board, "ContractSheetA", Vector3(-0.42, 1.12, 0.11), Vector3(0.45, 0.55, 0.04), mat_paper)
	add_visual_box(board, "ContractSheetB", Vector3(0.22, 1.05, 0.11), Vector3(0.45, 0.55, 0.04), mat_paper)
	add_visual_box(board, "GuildSeal", Vector3(0.0, 1.56, 0.12), Vector3(0.36, 0.22, 0.06), mat_accent)


static func _build_home_plot(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	size: Vector3,
	mat_wall: Material,
	mat_roof: Material,
	mat_wood: Material,
	mat_fence: Material,
	mat_window: Material,
	mat_vine: Material,
	mat_leaf: Material,
	mat_trim: Material,
	tier_style: String
) -> void:
	var plot: Node3D = Node3D.new()
	plot.name = node_name
	plot.position = pos
	parent.add_child(plot)

	build_townhouse(plot, "Residence", Vector3.ZERO, size, mat_wall, mat_roof, mat_wood, mat_window, mat_vine)

	# Front garden yard (extending south toward Residential Lane) with low picket fence + open garden gate
	var half_w: float = size.x * 0.5 + 1.1
	var yard_d: float = 3.2
	add_visual_box(plot, "GardenLawn", Vector3(0.0, 0.02, size.z * 0.5 + yard_d * 0.5), Vector3(half_w * 2.0, 0.04, yard_d), mat_leaf, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)

	# Low wooden garden fences leaving central 1.8m garden gate open for visiting!
	var gate_half: float = 0.95
	var wing_w: float = half_w - gate_half
	add_static_box(plot, "FenceFrontW", Vector3(-gate_half - wing_w * 0.5, 0.35, size.z * 0.5 + yard_d), Vector3(wing_w, 0.70, 0.18), mat_fence)
	add_static_box(plot, "FenceFrontE", Vector3(gate_half + wing_w * 0.5, 0.35, size.z * 0.5 + yard_d), Vector3(wing_w, 0.70, 0.18), mat_fence)
	add_static_box(plot, "FenceSideW", Vector3(-half_w, 0.35, size.z * 0.5 + yard_d * 0.5), Vector3(0.18, 0.70, yard_d), mat_fence)
	add_static_box(plot, "FenceSideE", Vector3(half_w, 0.35, size.z * 0.5 + yard_d * 0.5), Vector3(0.18, 0.70, yard_d), mat_fence)

	# Garden details scaled by Home tier
	add_visual_box(plot, "GardenShrubW", Vector3(-half_w + 0.7, 0.38, size.z * 0.5 + 1.0), Vector3(0.75, 0.65, 0.75), mat_leaf)
	if tier_style == "townhouse" or tier_style == "manor":
		add_visual_box(plot, "GardenBench", Vector3(half_w - 1.1, 0.28, size.z * 0.5 + 1.2), Vector3(1.2, 0.45, 0.5), mat_wood)
	if tier_style == "manor":
		var fountain: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_cylinder(0.65, 0.80, 0.45, 10), mat_trim, "ManorFountain")
		fountain.position = Vector3(-half_w + 1.3, 0.22, size.z * 0.5 + 2.0)
		plot.add_child(fountain)


static func _build_lantern_brazier(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	mat_stone: Material,
	mat_iron: Material,
	mat_flame: Material,
	lantern_lights: Array[OmniLight3D]
) -> void:
	var brazier: Node3D = Node3D.new()
	brazier.name = node_name
	brazier.position = pos
	parent.add_child(brazier)

	add_static_box(brazier, "Pedestal", Vector3(0.0, 0.45, 0.0), Vector3(0.65, 0.90, 0.65), mat_stone)
	var bowl: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_cylinder(0.46, 0.28, 0.32, 8), mat_iron, "Bowl")
	bowl.position = Vector3(0.0, 1.05, 0.0)
	brazier.add_child(bowl)

	var flame: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_cone(0.28, 0.45, 6), mat_flame, "Flame", GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	flame.position = Vector3(0.0, 1.35, 0.0)
	brazier.add_child(flame)

	var omni: OmniLight3D = OmniLight3D.new()
	omni.name = "BrazierLight"
	omni.position = Vector3(0.0, 1.55, 0.0)
	omni.light_color = Color(1.0, 0.72, 0.36)
	omni.light_energy = 1.45
	omni.omni_range = 8.0
	omni.shadow_enabled = false
	brazier.add_child(omni)
	lantern_lights.append(omni)
