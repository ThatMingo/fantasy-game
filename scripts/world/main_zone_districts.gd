class_name MainZoneDistricts
extends RefCounted
## Modular Kenney-powered district builders for the Main Zone capital:
## - Canal & Artisan Terrace (shimmering shader canal, twin arched Kenney bridges,
##   Blacksmith Workshop, Stitching Shop, Tradesfolk Guildhall, Y = 1.4)
## - Guildhall & Residential Quarter (Adventurers' & Merchants' Guilds, Cozy Inn +
##   Starting Home exterior stairs, Property Office, 3 Home plots, Y = 2.4)
## - Training Grounds & PvP Arena Ward (west wing, Y = 0.0)
## - Multi-tiered Distant Capital City Backdrop (castle towers, windmills, aqueduct)

const MAX_RAMP_ANGLE_DEG: float = 28.0
const PACK_TOWN: String = "fantasy-town"
const PACK_CASTLE: String = "castle"
const PACK_ARENA: String = "mini-arena"
const PACK_DUNGEON: String = "mini-dungeon"
const PACK_FOREST: String = "mini-forest"
const PACK_SHOP: String = "mini-shop"
const PACK_FURNITURE: String = "furniture"
const PACK_FOOD: String = "food"
const PACK_PLATFORMER: String = "platformer"

static var _water_shader_mat: ShaderMaterial = null
static var _cobble_plaza_mat: StandardMaterial3D = null
static var _cobble_road_mat: StandardMaterial3D = null


static func make_canal_water_material() -> ShaderMaterial:
	if _water_shader_mat != null:
		return _water_shader_mat
	var shader: Shader = Shader.new()
	shader.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform vec4 deep_color : source_color = vec4(0.08, 0.36, 0.48, 0.88);
uniform vec4 shallow_color : source_color = vec4(0.18, 0.62, 0.72, 0.82);
uniform vec4 glint_color : source_color = vec4(1.0, 0.86, 0.54, 1.0);

void vertex() {
	float t = TIME * 1.45;
	VERTEX.y += sin(VERTEX.z * 0.85 + t) * 0.025 + cos(VERTEX.x * 1.15 - t * 0.8) * 0.018;
}

void fragment() {
	float t = TIME;
	vec2 uv = UV * vec2(3.5, 18.0);
	float w1 = sin(uv.x * 2.4 + uv.y * 1.6 + t * 1.6);
	float w2 = cos(uv.x * 3.1 - uv.y * 2.2 - t * 1.25);
	float ripple = (w1 + w2) * 0.5;
	float edge_foam = smoothstep(0.38, 0.50, abs(UV.x - 0.5));
	float shimmer = smoothstep(0.68, 0.96, ripple);
	vec3 col = mix(deep_color.rgb, shallow_color.rgb, 0.45 + 0.35 * ripple);
	col = mix(col, vec3(0.76, 0.94, 0.96), edge_foam * 0.35);
	col += glint_color.rgb * shimmer * 0.28;
	ALBEDO = col;
	ROUGHNESS = mix(0.12, 0.26, edge_foam);
	METALLIC = 0.08;
	SPECULAR = 0.75;
	ALPHA = mix(deep_color.a, 0.92, edge_foam * 0.4);
	NORMAL = normalize(vec3(w1 * 0.14, 1.0, w2 * 0.14));
}
"""
	_water_shader_mat = ShaderMaterial.new()
	_water_shader_mat.shader = shader
	return _water_shader_mat


static func make_stylized_cobble_material(
	base_color: Color,
	mortar_color: Color,
	tile_scale: float = 1.0,
	is_plaza: bool = true
) -> StandardMaterial3D:
	if is_plaza and _cobble_plaza_mat != null:
		return _cobble_plaza_mat
	if not is_plaza and _cobble_road_mat != null:
		return _cobble_road_mat

	var img: Image = Image.create(128, 128, false, Image.FORMAT_RGB8)
	img.fill(mortar_color)
	var rows: int = 4 if is_plaza else 6
	var row_h: int = int(floor(128.0 / float(rows)))
	var cols: int = 4 if is_plaza else 5
	var col_w: int = int(floor(128.0 / float(cols)))
	for r: int in range(rows):
		var offset_x: int = int(floor(float(col_w) * 0.5)) if (r % 2 == 1) else 0
		for c: int in range(cols + 1):
			var seed_val: int = (r * 31 + c * 17) % 11
			var shade: float = 0.94 + float(seed_val) * 0.012
			var stone_col: Color = Color(
				clampf(base_color.r * shade, 0.0, 1.0),
				clampf(base_color.g * shade, 0.0, 1.0),
				clampf(base_color.b * shade, 0.0, 1.0)
			)
			var x0: int = c * col_w - offset_x + 2
			var y0: int = r * row_h + 2
			for py: int in range(y0, mini(128, y0 + row_h - 4)):
				for px_raw: int in range(x0, x0 + col_w - 4):
					var px: int = posmod(px_raw, 128)
					img.set_pixel(px, py, stone_col)

	var tex: ImageTexture = ImageTexture.create_from_image(img)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.uv1_scale = Vector3(tile_scale, tile_scale, tile_scale)
	mat.uv1_triplanar = true
	mat.roughness = 0.90
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if is_plaza:
		_cobble_plaza_mat = mat
	else:
		_cobble_road_mat = mat
	return mat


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
	var mat_wood: Material = mats["wood"] as Material
	var mat_wood_light: Material = mats["wood_light"] as Material
	var mat_crimson: Material = mats["banner_crimson"] as Material
	var mat_azure: Material = mats["banner_azure"] as Material
	var mat_gold: Material = mats["gold"] as Material
	var mat_canal_bed: Material = mats["canal_bed"] as Material
	var mat_window_glow: Material = mats["window_glow"] as Material
	var mat_lantern_glow: Material = mats["lantern_glow"] as Material
	var mat_ember_glow: Material = mats["ember_glow"] as Material

	var canal_group: Node3D = Node3D.new()
	canal_group.name = "CanalAndBridges"
	root.add_child(canal_group)

	# Shimmering teal canal with custom animated wave & golden glint shader
	add_static_box(canal_group, "CanalBed", Vector3(13.5, -1.65, -3.5), Vector3(6.2, 0.50, 39.0), mat_canal_bed)
	var water_mesh: MeshInstance3D = MeshFactory.make_mesh_instance(
		_create_subdivided_water_mesh(5.8, 39.0, 6, 32),
		make_canal_water_material(),
		"CanalWater",
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	water_mesh.position = Vector3(13.5, -0.52, -3.5)
	canal_group.add_child(water_mesh)

	# Embankment walls + dressed Kenney stone quay trims
	add_static_box(canal_group, "WestEmbankment", Vector3(10.35, -0.55, -3.5), Vector3(0.5, 1.1, 39.0), mat_stone_wall)
	add_static_box(canal_group, "EastEmbankment", Vector3(16.65, 0.15, -3.5), Vector3(0.5, 2.5, 39.0), mat_stone_wall)

	# Scenic watermill along north canal bank (X=15.0, Z=-20.8)
	var mill: Node3D = KenneyAssets.instantiate(PACK_TOWN, "watermill-wide", 1.75, 0.0, false)
	mill.name = "CanalWatermill"
	mill.position = Vector3(15.4, 0.25, -21.2)
	canal_group.add_child(mill)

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
	build_arched_bridge(canal_group, "ArchedBridgeSouth", Vector3(13.5, 0.0, -4.0), mat_stone_wall, mat_stone_dark, mat_wood, mat_wood, mat_lantern_glow, lantern_lights)
	build_arched_bridge(canal_group, "ArchedBridgeNorth", Vector3(13.5, 0.0, -16.0), mat_stone_wall, mat_stone_dark, mat_wood, mat_wood, mat_lantern_glow, lantern_lights)

	# Artisan Terrace landmarks & enterable workshops (keeping (21.0, 1.4, -4.0) open for Training Dummy!)
	var terrace_group: Node3D = Node3D.new()
	terrace_group.name = "ArtisanTerraceWorkshops"
	root.add_child(terrace_group)

	# 1. Tradesfolk Guildhall (X = 28.5, Z = -19.2, Y = 1.4, door at (28.5, 1.4, -16.8))
	build_kenney_building(terrace_group, "TradesfolkGuildHall", Vector3(28.5, 1.4, -19.2), 3, 2, 2, 2.2, {
		"roof_tint": Color(0.32, 0.44, 0.62),
		"wall_tint": Color(0.98, 0.88, 0.78),
		"has_door": true,
		"door_col": 1,
		"door_glow": mat_window_glow,
		"banner": "banner-green",
		"lantern_lights": lantern_lights,
		"emissive_mat": mat_lantern_glow,
		"sign_color": Color(0.24, 0.50, 0.80),
	})
	build_banner_post(terrace_group, "TradesfolkBannerW", Vector3(24.8, 1.4, -15.4), mat_wood, mat_azure, mat_gold)
	build_banner_post(terrace_group, "TradesfolkBannerE", Vector3(32.2, 1.4, -15.4), mat_wood, mat_azure, mat_gold)
	_build_notice_board(terrace_group, "TradesfolkGuildBoard", Vector3(25.6, 1.4, -15.5), mat_wood, mat_azure)

	# 2. Artisan Crafting Workshop (Blacksmith) at (29.8, 1.4, -10.5), door centered at (29.8, 1.4, -8.5)
	build_kenney_building(terrace_group, "ArtisanWorkshopBuilding", Vector3(29.8, 1.4, -10.5), 3, 2, 2, 1.85, {
		"roof_tint": Color(0.76, 0.34, 0.24),
		"wall_tint": Color(0.86, 0.80, 0.74),
		"has_door": true,
		"door_col": 1,
		"door_glow": mat_ember_glow,
		"banner": "banner-red",
		"lantern_lights": lantern_lights,
		"emissive_mat": mat_lantern_glow,
		"sign_color": Color(0.86, 0.44, 0.18),
	})
	_build_blacksmith_patio(terrace_group, Vector3(27.0, 1.4, -8.8), mat_stone_dark, mat_wood, mat_ember_glow, lantern_lights)

	# 3. Stitching Shop at (29.8, 1.4, 0.2), door centered at (29.8, 1.4, 2.5)
	build_kenney_building(terrace_group, "StitchingShopBuilding", Vector3(29.8, 1.4, 0.2), 3, 2, 2, 1.85, {
		"roof_tint": Color(0.56, 0.34, 0.72),
		"wall_tint": Color(0.98, 0.92, 0.82),
		"has_door": true,
		"door_col": 1,
		"door_glow": mat_window_glow,
		"banner": "banner-red",
		"lantern_lights": lantern_lights,
		"emissive_mat": mat_lantern_glow,
		"sign_color": Color(0.76, 0.30, 0.64),
	})
	_build_stitching_patio(terrace_group, Vector3(26.8, 1.4, 2.5), mat_wood_light)

	# Sergeant Oak banner & training pad beside (21.0, 1.4, -4.0)
	build_banner_post(terrace_group, "GuildBannerPost", Vector3(18.8, 1.4, -9.2), mat_wood, mat_crimson, mat_gold)
	_build_terrace_training_pad(terrace_group, Vector3(21.0, 1.4, -4.0), mat_stone_dark)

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
		build_iron_lantern(terrace_group, "ArtisanLantern_%d" % idx, artisan_lanterns[idx], mat_wood, mat_lantern_glow, lantern_lights)

	build_plaza_tree_planter(terrace_group, "ArtisanTreeSouth", Vector3(20.5, 1.4, 7.5), mat_stone_wall, mat_wood, mat_wood)
	build_plaza_tree_planter(terrace_group, "ArtisanTreeNorth", Vector3(19.5, 1.4, -11.8), mat_stone_wall, mat_wood, mat_wood)
	_build_x_balustrade(terrace_group, "TerraceSouthParapet", Vector3(25.6, 1.4, 12.6), 17.6, mat_stone_wall, mat_stone_dark)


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
	var mat_wood: Material = mats["wood"] as Material
	var mat_crimson: Material = mats["banner_crimson"] as Material
	var mat_gold: Material = mats["gold"] as Material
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
	var culvert: Node3D = KenneyAssets.instantiate(PACK_CASTLE, "wall-doorway", 2.8, 90.0, false)
	culvert.name = "CanalCulvertArch"
	culvert.position = Vector3(13.5, -0.45, -22.2)
	ground_group.add_child(culvert)

	var guild_group: Node3D = Node3D.new()
	guild_group.name = "GuildhallAndResidentialQuarter"
	root.add_child(guild_group)

	# Real Estate / Property Office (west side of guild terrace, X = -15.4, Z = -31.0)
	build_kenney_building(guild_group, "PropertyOffice", Vector3(-15.4, 2.4, -31.0), 2, 2, 2, 2.0, {
		"roof_tint": Color(0.76, 0.38, 0.26),
		"wall_tint": Color(0.98, 0.90, 0.80),
		"has_door": false,
		"door_glow": mat_window_glow,
		"lantern_lights": lantern_lights,
		"emissive_mat": mat_lantern_glow,
	})

	# Adventurers' Guildhall (X = -8.5, Z = -31.0, door at (-8.5, 2.4, -28.2))
	build_kenney_building(guild_group, "AdventurersGuildHall", Vector3(-8.5, 2.4, -31.0), 3, 2, 2, 2.4, {
		"roof_tint": Color(0.74, 0.28, 0.22),
		"wall_tint": Color(0.92, 0.84, 0.74),
		"has_door": true,
		"door_col": 1,
		"door_glow": mat_window_glow,
		"banner": "banner-red",
		"lantern_lights": lantern_lights,
		"emissive_mat": mat_lantern_glow,
		"sign_color": Color(0.78, 0.22, 0.22),
	})
	build_banner_post(guild_group, "AdventurersGuildBannerW", Vector3(-12.2, 2.4, -28.0), mat_wood, mat_crimson, mat_gold)
	build_banner_post(guild_group, "AdventurersGuildBannerE", Vector3(-4.8, 2.4, -28.0), mat_wood, mat_crimson, mat_gold)
	_build_notice_board(guild_group, "AdventurersGuildBoard", Vector3(-5.8, 2.4, -27.8), mat_wood, mat_crimson)

	# Merchants' Guildhall (X = +2.5, Z = -31.0, door at (2.5, 2.4, -28.2))
	build_kenney_building(guild_group, "MerchantsGuildHall", Vector3(2.5, 2.4, -31.0), 3, 2, 2, 2.4, {
		"roof_tint": Color(0.28, 0.42, 0.56),
		"wall_tint": Color(0.98, 0.90, 0.80),
		"has_door": true,
		"door_col": 1,
		"door_glow": mat_window_glow,
		"banner": "banner-green",
		"lantern_lights": lantern_lights,
		"emissive_mat": mat_lantern_glow,
		"sign_color": Color(0.86, 0.68, 0.24),
	})
	build_banner_post(guild_group, "MerchantsGuildBannerW", Vector3(-1.2, 2.4, -28.0), mat_wood, mat_gold, mat_crimson)
	build_banner_post(guild_group, "MerchantsGuildBannerE", Vector3(6.2, 2.4, -28.0), mat_wood, mat_gold, mat_crimson)
	_build_notice_board(guild_group, "MerchantsGuildBoard", Vector3(5.2, 2.4, -27.8), mat_wood, mat_gold)

	# Cozy Inn & Tavern (door at (13.5, 2.4, -28.0)) + Starting Home exterior side entry ((16.8, 2.4, -28.0))
	build_kenney_building(guild_group, "CozyInnAndStartingHome", Vector3(13.5, 2.4, -30.8), 3, 2, 2, 2.0, {
		"roof_tint": Color(0.78, 0.40, 0.26),
		"wall_tint": Color(0.96, 0.84, 0.72),
		"has_door": true,
		"door_col": 1,
		"door_glow": mat_window_glow,
		"banner": "banner-red",
		"lantern_lights": lantern_lights,
		"emissive_mat": mat_lantern_glow,
		"sign_color": Color(0.94, 0.68, 0.24),
	})
	_build_starting_home_exterior_entry(guild_group, Vector3(16.8, 2.4, -29.8), mat_window_glow, mat_lantern_glow, lantern_lights)

	# Cozy outdoor tavern dining terrace east of Inn stairs
	_build_tavern_dining_set(guild_group, Vector3(19.6, 2.4, -29.0))

	# 3 Physical Purchasable Homes along North Residential Lane (Z = -41.5)
	_build_home_plot(guild_group, "HomePlot_Cottage", Vector3(-12.0, 2.4, -41.5), 2, 2, 1, 2.2, Color(0.76, 0.38, 0.26), "cottage", mat_window_glow, mat_lantern_glow, lantern_lights)
	_build_home_plot(guild_group, "HomePlot_Townhouse", Vector3(0.5, 2.4, -41.5), 3, 2, 2, 2.1, Color(0.32, 0.44, 0.56), "townhouse", mat_window_glow, mat_lantern_glow, lantern_lights)
	_build_home_plot(guild_group, "HomePlot_Manor", Vector3(14.0, 2.4, -41.5), 3, 2, 2, 2.5, Color(0.28, 0.38, 0.54), "manor", mat_window_glow, mat_lantern_glow, lantern_lights)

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
		build_iron_lantern(guild_group, "GuildLantern_%d" % idx, guild_lanterns[idx], mat_wood, mat_lantern_glow, lantern_lights)

	build_plaza_tree_planter(guild_group, "GuildTreePlaza", Vector3(-5.0, 2.4, -24.5), mat_stone_wall, mat_wood, mat_wood)
	build_plaza_tree_planter(guild_group, "GuildTreeEast", Vector3(20.2, 2.4, -25.2), mat_stone_wall, mat_wood, mat_wood)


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
	var mat_wood: Material = mats["wood"] as Material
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

	# Armory building along -Z edge (Z = -18.8)
	build_kenney_building(ward_group, "TrainingArmory", Vector3(-24.5, 0.0, -18.8), 3, 1, 2, 2.2, {
		"roof_tint": Color(0.72, 0.32, 0.24),
		"wall_tint": Color(0.84, 0.78, 0.72),
		"has_door": false,
		"door_glow": mat_window_glow,
		"banner": "banner-red",
		"lantern_lights": lantern_lights,
		"emissive_mat": mat_lantern_glow,
	})

	# Kenney weapon rack, barrels, crates, and archery target
	var rack: Node3D = KenneyAssets.instantiate(PACK_ARENA, "weapon-rack", 2.0, 0.0, true)
	rack.name = "WestWeaponRack"
	rack.position = Vector3(-20.2, 0.0, -15.0)
	KenneyAssets.add_collision_box(rack)
	ward_group.add_child(rack)

	var target: Node3D = KenneyAssets.instantiate(PACK_FOREST, "target", 2.1, 180.0, true)
	target.name = "PracticeTarget"
	target.position = Vector3(-28.8, 0.0, -14.8)
	KenneyAssets.add_collision_box(target)
	ward_group.add_child(target)

	var barrel_a: Node3D = KenneyAssets.instantiate(PACK_DUNGEON, "barrel", 1.8, 20.0, true)
	barrel_a.name = "TrainingBarrel"
	barrel_a.position = Vector3(-18.6, 0.0, -14.8)
	KenneyAssets.add_collision_box(barrel_a)
	ward_group.add_child(barrel_a)

	# Training pad rings under dummy positions (-22.5, 0, -8.5) and (-22.5, 0, -13.5)
	for d_idx: int in range(2):
		var dz: float = -8.5 if d_idx == 0 else -13.5
		var pad: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_cylinder(1.4, 1.5, 0.04, 12), mat_stone_dark, "WestTrainingPad_%d" % d_idx, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		pad.position = Vector3(-22.5, 0.02, dz)
		ward_group.add_child(pad)

	var spar_pad: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_cylinder(1.8, 1.9, 0.04, 14), mat_plaza_trim, "SparringPad", GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	spar_pad.position = Vector3(-27.5, 0.02, -11.0)
	ward_group.add_child(spar_pad)

	# Wooden fence separating Training Grounds south edge while keeping street at Z = -2..-6 open
	_build_kenney_fence_run(ward_group, "TrainingSouthRail", Vector3(-25.5, 0.0, -1.6), 12.0, true, true)
	build_iron_lantern(ward_group, "TrainingLanternE", Vector3(-17.8, 0.0, -14.5), mat_wood, mat_lantern_glow, lantern_lights)
	build_iron_lantern(ward_group, "TrainingLanternW", Vector3(-31.2, 0.0, -14.5), mat_wood, mat_lantern_glow, lantern_lights)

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

	# 12-segment walled circular stone arena using Kenney mini-arena walls/borders
	var seg_count: int = 12
	var ring_radius: float = 6.2
	for i: int in range(seg_count):
		if i == 0:
			continue
		var angle: float = float(i) * (TAU / float(seg_count))
		var sx: float = arena_center.x + cos(angle) * ring_radius
		var sz: float = arena_center.z + sin(angle) * ring_radius
		var is_back_arc: bool = (cos(angle) < 0.15 and sin(angle) < 0.25)
		var wall_h: float = 2.0 if is_back_arc else 0.72

		var body: StaticBody3D = StaticBody3D.new()
		body.name = "ArenaWall_%d" % i
		body.position = Vector3(sx, 0.0, sz)
		body.rotation.y = -angle + PI * 0.5
		body.collision_layer = Terms.LAYER_WORLD
		body.collision_mask = 0
		ward_group.add_child(body)

		var col_shape: BoxShape3D = BoxShape3D.new()
		col_shape.size = Vector3(3.15, wall_h, 0.85)
		var col: CollisionShape3D = CollisionShape3D.new()
		col.shape = col_shape
		col.position = Vector3(0.0, wall_h * 0.5, 0.0)
		body.add_child(col)

		var seg_model: String = "wall" if is_back_arc else "border-straight"
		var seg_scale_y: float = 2.0 if is_back_arc else 1.4
		var wall_vis: Node3D = KenneyAssets.instantiate(PACK_ARENA, seg_model, 1.0, 0.0, true)
		wall_vis.scale = Vector3(3.15, seg_scale_y, 1.2)
		body.add_child(wall_vis)

	# Stone Archway Entrance at X = -33.3, Z = -4.0 using Kenney mini-arena gate & columns
	var arch_gate: Node3D = KenneyAssets.instantiate(PACK_ARENA, "wall-gate", 3.4, 90.0, true)
	arch_gate.name = "ArenaArchway"
	arch_gate.position = Vector3(-33.3, 0.0, -4.0)
	ward_group.add_child(arch_gate)
	add_static_box(ward_group, "ArenaArchPillarN", Vector3(-33.3, 1.5, -6.2), Vector3(1.1, 3.0, 1.1), mat_stone_dark, false)
	add_static_box(ward_group, "ArenaArchPillarS", Vector3(-33.3, 1.5, -1.8), Vector3(1.1, 3.0, 1.1), mat_stone_dark, false)

	# Heraldic banners & 4 lantern braziers around PvP Arena
	build_banner_post(ward_group, "ArenaBannerNW", Vector3(-43.8, 0.0, -9.2), mat_wood, mat_crimson, mat_gold)
	build_banner_post(ward_group, "ArenaBannerNE", Vector3(-35.2, 0.0, -9.2), mat_wood, mat_azure, mat_gold)
	build_banner_post(ward_group, "ArenaBannerSW", Vector3(-43.8, 0.0, 1.2), mat_wood, mat_gold, mat_crimson)
	build_banner_post(ward_group, "ArenaBannerSE", Vector3(-35.2, 0.0, 1.2), mat_wood, mat_azure, mat_gold)

	var brazier_offsets: Array[Vector3] = [
		Vector3(-4.5, 0.0, -4.5),
		Vector3(4.5, 0.0, -4.5),
		Vector3(-4.5, 0.0, 4.5),
		Vector3(4.5, 0.0, 4.5),
	]
	for idx: int in range(brazier_offsets.size()):
		_build_lantern_brazier(ward_group, "ArenaBrazier_%d" % idx, arena_center + brazier_offsets[idx], mat_iron, mat_ember_glow, lantern_lights)

	build_plaza_tree_planter(ward_group, "WestWardTreeSW", Vector3(-28.5, 0.0, 5.5), mat_stone_wall, mat_wood, mat_wood)
	build_plaza_tree_planter(ward_group, "WestWardTreeGate", Vector3(-19.5, 0.0, 6.0), mat_stone_wall, mat_wood, mat_wood)


static func build_capital_backdrop(
	root: Node3D,
	mats: Dictionary
) -> void:
	var mat_leaf_a: Material = mats["foliage"] as Material

	var backdrop: Node3D = Node3D.new()
	backdrop.name = "CapitalCityBackdrop"
	root.add_child(backdrop)

	# Multi-tiered distant medieval castle towers, spires & half-timbered houses beyond north/west walls
	var tower_specs: Array[Dictionary] = [
		{"pos": Vector3(-34.0, 2.4, -54.0), "style": "square", "scale": 4.2, "roof_tint": Color(0.76, 0.36, 0.26)},
		{"pos": Vector3(-20.0, 2.4, -56.0), "style": "hex", "scale": 4.8, "roof_tint": Color(0.32, 0.42, 0.56)},
		{"pos": Vector3(-5.0, 2.4, -57.5), "style": "square", "scale": 5.4, "roof_tint": Color(0.78, 0.36, 0.24)},
		{"pos": Vector3(10.0, 2.4, -55.0), "style": "hex", "scale": 4.6, "roof_tint": Color(0.34, 0.44, 0.56)},
		{"pos": Vector3(24.0, 2.4, -54.0), "style": "square", "scale": 4.2, "roof_tint": Color(0.74, 0.34, 0.24)},
		{"pos": Vector3(-54.0, 0.0, -28.0), "style": "square", "scale": 4.0, "roof_tint": Color(0.74, 0.36, 0.26)},
		{"pos": Vector3(-54.5, 0.0, -12.0), "style": "hex", "scale": 4.4, "roof_tint": Color(0.30, 0.40, 0.54)},
		{"pos": Vector3(-53.5, 0.0, 4.0), "style": "square", "scale": 3.8, "roof_tint": Color(0.76, 0.38, 0.26)},
	]
	for i: int in range(tower_specs.size()):
		var spec: Dictionary = tower_specs[i]
		var pos: Vector3 = spec["pos"] as Vector3
		var sc: float = float(spec["scale"])
		var style: String = str(spec["style"])
		var r_tint: Color = spec["roof_tint"] as Color
		_build_backdrop_tower(backdrop, "DistantTower_%d" % i, pos, sc, style, r_tint)

	# Iconic distant windmill overlooking the western ridge
	var mill: Node3D = KenneyAssets.instantiate(PACK_TOWN, "windmill", 2.8, 35.0, true)
	mill.name = "DistantWindmill"
	mill.position = Vector3(-42.0, 2.4, -51.5)
	backdrop.add_child(mill)

	# Distant stone aqueduct arches crossing north-east skyline (X = +10..+40, Z = -50)
	for a_idx: int in range(5):
		var ax: float = 12.0 + float(a_idx) * 5.8
		var span: Node3D = KenneyAssets.instantiate(PACK_CASTLE, "bridge-straight-pillar", 6.2, 0.0, true)
		span.name = "AqueductSpan_%d" % a_idx
		span.position = Vector3(ax, 2.4, -50.0)
		backdrop.add_child(span)

	# Rolling green hills & lush cypress/tree skyline beyond outer bounds
	var hill: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_box(Vector3(114.0, 4.5, 18.0)), mat_leaf_a, "DistantHillside")
	hill.position = Vector3(-6.0, 0.8, -66.0)
	backdrop.add_child(hill)

	var bg_trees: Array[String] = ["tree-high", "tree-high-round", "tree", "tree-high-crooked"]
	for i: int in range(14):
		var tx: float = -46.0 + float(i) * 7.2
		var tz: float = -49.5 - float(i % 3) * 2.4
		var t_node: Node3D = KenneyAssets.instantiate(PACK_TOWN, bg_trees[i % bg_trees.size()], 2.6 + float(i % 2) * 0.5, float(i * 47), true)
		t_node.name = "DistantTree_%d" % i
		t_node.position = Vector3(tx, 2.4, tz)
		backdrop.add_child(t_node)


# ---------------------------------------------------------------------------
# Modular Kenney Architecture & Prop Builders (Shared by Main & Wild Zones)
# ---------------------------------------------------------------------------

static func build_kenney_building(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	nx: int,
	nz: int,
	floors: int,
	tile: float,
	opts: Dictionary = {}
) -> Node3D:
	var house: Node3D = Node3D.new()
	house.name = node_name
	house.position = pos
	house.rotation_degrees.y = float(opts.get("y_rot_deg", 0.0))
	parent.add_child(house)

	var total_w: float = float(nx) * tile
	var total_d: float = float(nz) * tile
	var wall_h: float = float(floors) * tile
	var door_col: int = clampi(int(opts.get("door_col", int(floor(float(nx) * 0.5)))), 0, nx - 1)
	var has_door: bool = bool(opts.get("has_door", false))
	var door_glow: Material = opts.get("door_glow", null) as Material
	var wall_tint: Color = opts.get("wall_tint", Color(0.95, 0.87, 0.76)) as Color
	var roof_tint: Color = opts.get("roof_tint", Color(0.74, 0.36, 0.25)) as Color

	# Solid recessed inner core so glowing windows never reveal empty space, plus single clean collider.
	# Inset core visual by 0.18*tile per side (> 0.10*tile wall thickness) to prevent any Z-fighting.
	var core_mat: StandardMaterial3D = MeshFactory.make_matte_material(wall_tint, 0.90)
	add_static_box(house, "Collider", Vector3(0.0, wall_h * 0.5, 0.0), Vector3(total_w - 0.12, wall_h, total_d - 0.12), core_mat, false)
	add_visual_box(house, "InnerCore", Vector3(0.0, (wall_h - 0.16) * 0.5, 0.0), Vector3(total_w - tile * 0.36, wall_h - 0.16, total_d - tile * 0.36), core_mat)

	if door_glow != null:
		add_visual_box(house, "WarmWindowCore", Vector3(0.0, wall_h * 0.55, 0.0), Vector3(total_w - tile * 0.32, wall_h * 0.70, total_d - tile * 0.32), door_glow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)

	# Build modular exterior walls floor by floor
	for f: int in range(floors):
		var fy: float = float(f) * tile
		var is_ground: bool = (f == 0)
		for ix: int in range(nx):
			var cx: float = (float(ix) - float(nx - 1) * 0.5) * tile
			for iz: int in range(nz):
				var cz: float = (float(iz) - float(nz - 1) * 0.5) * tile

				# Front wall (+Z)
				if iz == nz - 1:
					var w_name: String = "wall"
					if is_ground and has_door and ix == door_col:
						w_name = "wall-doorway-round"
					elif is_ground:
						w_name = "wall-window-stone" if (ix % 2 == 0) else "wall-arch-top"
					else:
						w_name = "wall-wood-window-glass" if (ix % 2 == 0) else "wall-wood-window-shutters"
					var w_front: Node3D = KenneyAssets.instantiate(PACK_TOWN, w_name, tile, -90.0, false)
					w_front.position = Vector3(cx, fy, cz)
					house.add_child(w_front)
					if not is_ground:
						var ov: Node3D = KenneyAssets.instantiate(PACK_TOWN, "overhang", tile, -90.0, false)
						ov.position = Vector3(cx, fy - tile * 0.12, cz + tile * 0.06)
						house.add_child(ov)

				# Back wall (-Z)
				if iz == 0:
					var wb_name: String = "wall" if is_ground else "wall-wood"
					var w_back: Node3D = KenneyAssets.instantiate(PACK_TOWN, wb_name, tile, 90.0, false)
					w_back.position = Vector3(cx, fy, cz)
					house.add_child(w_back)

				# East side wall (+X)
				if ix == nx - 1:
					var we_name: String = "wall-window-small" if is_ground else "wall-wood-detail-cross"
					var w_east: Node3D = KenneyAssets.instantiate(PACK_TOWN, we_name, tile, 0.0, false)
					w_east.position = Vector3(cx, fy, cz)
					house.add_child(w_east)

				# West side wall (-X)
				if ix == 0:
					var ww_name: String = "wall" if is_ground else "wall-wood-detail-diagonal"
					var w_west: Node3D = KenneyAssets.instantiate(PACK_TOWN, ww_name, tile, 180.0, false)
					w_west.position = Vector3(cx, fy, cz)
					house.add_child(w_west)

	# Pitched roofs at Y = wall_h
	for ix: int in range(nx):
		var cx: float = (float(ix) - float(nx - 1) * 0.5) * tile
		if nz == 1:
			var r_one: Node3D = KenneyAssets.instantiate(PACK_TOWN, "roof-high-gable", tile, 0.0, false)
			r_one.position = Vector3(cx, wall_h, 0.0)
			KenneyAssets.tint_materials(r_one, roof_tint, 0.55)
			house.add_child(r_one)
		else:
			for iz: int in range(nz):
				var cz: float = (float(iz) - float(nz - 1) * 0.5) * tile
				var is_front: bool = (iz == nz - 1)
				var r_model: String = "roof-window" if (is_front and ix == door_col) else "roof"
				var r_rot: float = 90.0 if is_front else -90.0
				var r_piece: Node3D = KenneyAssets.instantiate(PACK_TOWN, r_model, tile, r_rot, false)
				r_piece.position = Vector3(cx, wall_h, cz)
				KenneyAssets.tint_materials(r_piece, roof_tint, 0.55)
				house.add_child(r_piece)

	# Chimney on back roof edge
	var chimney: Node3D = KenneyAssets.instantiate(PACK_TOWN, "chimney", tile * 0.9, 90.0, false)
	chimney.name = "Chimney"
	chimney.position = Vector3((float(nx - 1) * 0.5) * tile * 0.55, wall_h + tile * 0.35, -total_d * 0.25)
	house.add_child(chimney)

	# Hanging banner & cozy greenery / flower boxes along front facade
	var banner_file: String = str(opts.get("banner", ""))
	if not banner_file.is_empty():
		var b_node: Node3D = KenneyAssets.instantiate(PACK_TOWN, banner_file, tile * 0.85, -90.0, false)
		b_node.name = "FacadeBanner"
		b_node.position = Vector3(-total_w * 0.28, tile * 0.72, total_d * 0.5 - tile * 0.38)
		house.add_child(b_node)

	for f_idx: int in range(nx):
		if has_door and f_idx == door_col:
			continue
		var fx: float = (float(f_idx) - float(nx - 1) * 0.5) * tile
		var flower: Node3D = KenneyAssets.instantiate(PACK_PLATFORMER, "flowers" if f_idx % 2 == 0 else "flowers-tall", 1.15, 0.0, true)
		flower.position = Vector3(fx, 0.0, total_d * 0.5 + 0.35)
		house.add_child(flower)

	var ivy: Node3D = KenneyAssets.instantiate(PACK_PLATFORMER, "plant", 1.3, 0.0, false)
	ivy.position = Vector3(total_w * 0.36, tile * 0.9, total_d * 0.5 + 0.12)
	house.add_child(ivy)

	# Unmistakable warm glowing doorway + flanking lanterns + signboard for enterable buildings
	if has_door:
		var door_x: float = (float(door_col) - float(nx - 1) * 0.5) * tile
		var door_z: float = total_d * 0.5
		var l_lights: Array = opts.get("lantern_lights", []) as Array
		var em_mat: Material = opts.get("emissive_mat", door_glow) as Material
		var sign_col: Color = opts.get("sign_color", Color(0.92, 0.68, 0.26)) as Color
		build_enterable_door_accent(house, Vector3(door_x, 0.0, door_z), door_glow, em_mat, l_lights, sign_col)

	return house


static func build_enterable_door_accent(
	parent: Node3D,
	door_local_pos: Vector3,
	door_glow: Material,
	lantern_glow: Material,
	lantern_lights: Array,
	sign_color: Color
) -> void:
	# Warm glowing arched doorway interior recess
	if door_glow != null:
		add_visual_box(parent, "DoorWarmGlow", door_local_pos + Vector3(0.0, 0.92, -0.02), Vector3(1.05, 1.78, 0.10), door_glow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)

	# Stone threshold & hanging sign bracket above doorway
	var mat_step: StandardMaterial3D = MeshFactory.make_stone_material(Color(0.84, 0.76, 0.64))
	add_visual_box(parent, "DoorThreshold", door_local_pos + Vector3(0.0, 0.05, 0.36), Vector3(1.65, 0.10, 0.72), mat_step, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)

	var mat_sign: StandardMaterial3D = MeshFactory.make_matte_material(sign_color, 0.65)
	add_visual_box(parent, "DoorSignBoard", door_local_pos + Vector3(0.0, 2.38, 0.38), Vector3(1.25, 0.44, 0.12), mat_sign)

	# Flanking miniature lanterns & warm porch light
	for side: float in [-0.95, 0.95]:
		var l_prop: Node3D = KenneyAssets.instantiate(PACK_TOWN, "lantern", 0.95, 0.0, true)
		l_prop.position = door_local_pos + Vector3(side, 0.0, 0.28)
		parent.add_child(l_prop)
		if lantern_glow != null:
			add_visual_box(parent, "DoorBulb", door_local_pos + Vector3(side, 1.24, 0.28), Vector3(0.18, 0.22, 0.18), lantern_glow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)

	var porch_light: OmniLight3D = OmniLight3D.new()
	porch_light.name = "DoorPorchLight"
	porch_light.position = door_local_pos + Vector3(0.0, 1.95, 0.75)
	porch_light.light_color = Color(1.0, 0.78, 0.42)
	porch_light.light_energy = 1.45
	porch_light.omni_range = 6.5
	porch_light.shadow_enabled = false
	parent.add_child(porch_light)
	lantern_lights.append(porch_light)


static func build_arched_bridge(
	parent: Node3D,
	node_name: String,
	center: Vector3,
	mat_stone: Material,
	mat_dark: Material,
	_mat_vine: Material,
	mat_iron: Material,
	mat_glow: Material,
	lantern_lights: Array[OmniLight3D]
) -> void:
	var bridge: Node3D = Node3D.new()
	bridge.name = node_name
	bridge.position = center
	parent.add_child(bridge)

	# Rock-solid snag-free walkable ramps (<= 28 deg) + rails on LAYER_WORLD
	add_sloped_ramp(bridge, "WestBridgeRamp", Vector3(-4.7, 0.0, 0.0), Vector3(0.0, 1.65, 0.0), 3.6, mat_stone)
	add_static_box(bridge, "BridgeCrown", Vector3(0.2, 1.45, 0.0), Vector3(1.2, 0.40, 3.6), mat_stone)
	add_sloped_ramp(bridge, "EastBridgeRamp", Vector3(0.0, 1.65, 0.0), Vector3(4.1, 1.40, 0.0), 3.6, mat_stone)
	add_static_box(bridge, "BridgeRailNorth", Vector3(0.0, 1.75, -1.75), Vector3(7.6, 0.65, 0.26), mat_dark, false)
	add_static_box(bridge, "BridgeRailSouth", Vector3(0.0, 1.75, 1.75), Vector3(7.6, 0.65, 0.26), mat_dark, false)

	# Kenney Castle Kit arched bridge piers + clean sandstone parapets & flower accents (no clipping fence spikes)
	for bx: float in [-2.6, 0.0, 2.6]:
		var arch: Node3D = KenneyAssets.instantiate(PACK_CASTLE, "bridge-straight" if bx == 0.0 else "bridge-straight-pillar", 2.9, 90.0, false)
		arch.position = Vector3(bx, -1.65, 0.0)
		bridge.add_child(arch)

	var mat_parapet: StandardMaterial3D = MeshFactory.make_stone_material(Color(0.86, 0.76, 0.64))
	var mat_cap: StandardMaterial3D = MeshFactory.make_stone_material(Color(0.76, 0.65, 0.54))
	for rz: float in [-1.75, 1.75]:
		add_visual_box(bridge, "ParapetSide_%s" % ("N" if rz < 0.0 else "S"), Vector3(0.0, 1.72, rz), Vector3(6.8, 0.44, 0.24), mat_parapet)
		add_visual_box(bridge, "ParapetCap_%s" % ("N" if rz < 0.0 else "S"), Vector3(0.0, 1.98, rz), Vector3(7.0, 0.12, 0.32), mat_cap)
		for px: float in [-3.4, 3.4]:
			var post: Node3D = KenneyAssets.instantiate(PACK_TOWN, "pillar-stone", 1.15, 0.0, true)
			post.position = Vector3(px, 1.25, rz)
			bridge.add_child(post)

	for iv_x: float in [-1.6, 1.4]:
		var ivy: Node3D = KenneyAssets.instantiate(PACK_PLATFORMER, "flowers", 1.15, 0.0, false)
		ivy.position = Vector3(iv_x, 1.48, 1.92)
		bridge.add_child(ivy)

	build_iron_lantern(bridge, "BridgeLantern", Vector3(0.0, 1.95, -1.75), mat_iron, mat_glow, lantern_lights)


static func build_townhouse(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	size: Vector3,
	mat_wall: Material,
	mat_roof: Material,
	_mat_wood: Material,
	mat_window: Material,
	_mat_vine: Material
) -> void:
	var nx: int = maxi(2, int(round(size.x / 2.4)))
	var nz: int = maxi(1, int(round(size.z / 2.4)))
	var floors: int = 2 if size.y >= 4.0 else 1
	var wall_col: Color = (mat_wall as StandardMaterial3D).albedo_color if mat_wall is StandardMaterial3D else Color(0.95, 0.87, 0.76)
	var roof_col: Color = (mat_roof as StandardMaterial3D).albedo_color if mat_roof is StandardMaterial3D else Color(0.76, 0.36, 0.25)
	build_kenney_building(parent, node_name, pos, nx, nz, floors, 2.2, {
		"wall_tint": wall_col,
		"roof_tint": roof_col,
		"door_glow": mat_window,
	})


static func build_iron_lantern(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	_mat_iron: Material,
	mat_glow: Material,
	lantern_lights: Array[OmniLight3D]
) -> void:
	var post: Node3D = Node3D.new()
	post.name = node_name
	post.position = pos
	parent.add_child(post)

	var model: Node3D = KenneyAssets.instantiate(PACK_TOWN, "lantern", 1.62, 0.0, true)
	model.name = "KenneyLantern"
	post.add_child(model)

	if mat_glow != null:
		var bulb: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_box(Vector3(0.24, 0.30, 0.24)), mat_glow, "LanternBulb", GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		bulb.position = Vector3(0.0, 2.15, 0.0)
		post.add_child(bulb)

	var omni: OmniLight3D = OmniLight3D.new()
	omni.name = "LanternLight"
	omni.position = Vector3(0.0, 2.22, 0.0)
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
	_mat_stone: Material,
	_mat_wood: Material,
	_mat_leaf: Material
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
	cyl_shape.height = 0.85
	var col: CollisionShape3D = CollisionShape3D.new()
	col.shape = cyl_shape
	col.position = Vector3(0.0, 0.42, 0.0)
	planter.add_child(col)

	var rim: Node3D = KenneyAssets.instantiate(PACK_TOWN, "fountain-round", 1.15, 0.0, true)
	rim.name = "StonePlanterRim"
	group.add_child(rim)

	var tree: Node3D = KenneyAssets.instantiate(PACK_TOWN, "tree-high-round", 1.65, 25.0, true)
	tree.name = "PlanterTree"
	tree.position = Vector3(0.0, 0.15, 0.0)
	group.add_child(tree)

	for i: int in range(3):
		var ang: float = float(i) * (TAU / 3.0) + 0.4
		var fl: Node3D = KenneyAssets.instantiate(PACK_PLATFORMER, "flowers" if i % 2 == 0 else "flowers-tall", 0.95, float(i) * 90.0, true)
		fl.position = Vector3(cos(ang) * 0.62, 0.24, sin(ang) * 0.62)
		group.add_child(fl)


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

	var pole_mat: Material = mat_iron if mat_iron != null else MeshFactory.make_matte_material(Color(0.22, 0.22, 0.26), 0.5, 0.4)
	var gold_mat: Material = mat_gold if mat_gold != null else MeshFactory.make_matte_material(Color(0.92, 0.74, 0.28), 0.38, 0.35)
	var pole: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_cylinder(0.055, 0.075, 2.55, 8), pole_mat, "BannerPole")
	pole.position = Vector3(0.0, 1.275, 0.0)
	b.add_child(pole)

	var finial: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_sphere(0.11, 8, 5), gold_mat, "BannerFinial")
	finial.position = Vector3(0.0, 2.60, 0.0)
	b.add_child(finial)

	var cloth_col: Color = (mat_cloth as StandardMaterial3D).albedo_color if mat_cloth is StandardMaterial3D else Color(0.74, 0.18, 0.20)
	var pennant: Node3D = KenneyAssets.instantiate(PACK_CASTLE, "flag-pennant", 1.35, 0.0, false)
	pennant.name = "CastlePennant"
	pennant.position = Vector3(0.0, 1.50, 0.0)
	KenneyAssets.tint_materials(pennant, cloth_col, 0.70)
	b.add_child(pennant)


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
		body.add_child(MeshFactory.make_mesh_instance(MeshFactory.create_box(size), mat, "Mesh"))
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
	body.add_child(MeshFactory.make_mesh_instance(MeshFactory.create_box(shape.size), mat, "Mesh"))


# ---------------------------------------------------------------------------
# Private Helpers
# ---------------------------------------------------------------------------

static func _create_subdivided_water_mesh(width: float, depth: float, seg_x: int, seg_z: int) -> ArrayMesh:
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(width, depth)
	plane.subdivide_width = seg_x
	plane.subdivide_depth = seg_z
	var st: SurfaceTool = SurfaceTool.new()
	st.create_from(plane, 0)
	return st.commit()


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
	body.add_child(MeshFactory.make_mesh_instance(MeshFactory.create_box(shape.size), mat_step, "RampBase"))

	for i: int in range(step_count):
		var t: float = (float(i) + 0.5) / float(step_count)
		var step_pos: Vector3 = start_pos.lerp(end_pos, t)
		add_visual_box(container, "Step_%d" % i, step_pos + Vector3(0.0, -0.05, 0.0), Vector3(width_x - 0.3, 0.12, horiz / float(step_count)), mat_trim)

	var cheek_h: float = 0.72
	for side: float in [-1.0, 1.0]:
		add_static_box(container, "StairCheek_%s" % ("W" if side < 0.0 else "E"), mid + Vector3(side * (width_x * 0.5 + 0.22), cheek_h * 0.5, 0.0), Vector3(0.42, cheek_h + absf(dy), horiz + 0.3), mat_trim)


static func _build_balustrade_segment(
	parent: Node3D,
	node_name: String,
	center: Vector3,
	length_z: float,
	mat_stone: Material,
	_mat_cap: Material
) -> void:
	add_static_box(parent, node_name + "_Collider", center + Vector3(0.0, 0.45, 0.0), Vector3(0.38, 0.90, length_z), mat_stone, false)
	var count: int = maxi(1, int(ceil(length_z / 1.65)))
	var step: float = length_z / float(count)
	for i: int in range(count):
		var z_off: float = -length_z * 0.5 + step * (float(i) + 0.5)
		var seg: Node3D = KenneyAssets.instantiate(PACK_TOWN, "fence", 1.65, 0.0, true)
		seg.position = center + Vector3(-0.74, 0.0, z_off)
		parent.add_child(seg)
		if i % 2 == 0:
			var post: Node3D = KenneyAssets.instantiate(PACK_TOWN, "pillar-stone", 0.95, 0.0, true)
			post.position = center + Vector3(0.0, 0.0, z_off)
			parent.add_child(post)


static func _build_x_balustrade(
	parent: Node3D,
	node_name: String,
	center: Vector3,
	length_x: float,
	mat_stone: Material,
	_mat_cap: Material
) -> void:
	add_static_box(parent, node_name + "_Collider", center + Vector3(0.0, 0.42, 0.0), Vector3(length_x, 0.84, 0.38), mat_stone, false)
	var count: int = maxi(1, int(ceil(length_x / 1.65)))
	var step: float = length_x / float(count)
	for i: int in range(count):
		var x_off: float = -length_x * 0.5 + step * (float(i) + 0.5)
		var seg: Node3D = KenneyAssets.instantiate(PACK_TOWN, "fence", 1.65, -90.0, true)
		seg.position = center + Vector3(x_off, 0.0, -0.74)
		parent.add_child(seg)
		if i % 2 == 0:
			var post: Node3D = KenneyAssets.instantiate(PACK_TOWN, "pillar-stone", 0.95, 0.0, true)
			post.position = center + Vector3(x_off, 0.0, 0.0)
			parent.add_child(post)


static func _build_kenney_fence_run(
	parent: Node3D,
	node_name: String,
	center: Vector3,
	length_x: float,
	with_collider: bool = true,
	wood_style: bool = true
) -> void:
	var group: Node3D = Node3D.new()
	group.name = node_name
	group.position = center
	parent.add_child(group)
	if with_collider:
		add_static_box(group, "FenceCollider", Vector3(0.0, 0.45, 0.0), Vector3(length_x, 0.90, 0.32), null, false)
	var pack: String = PACK_TOWN if wood_style else PACK_PLATFORMER
	var model: String = "fence" if wood_style else "fence-straight"
	var count: int = maxi(1, int(ceil(length_x / 2.0)))
	var step: float = length_x / float(count)
	for i: int in range(count):
		var x_off: float = -length_x * 0.5 + step * (float(i) + 0.5)
		var piece: Node3D = KenneyAssets.instantiate(pack, model, 2.0, -90.0 if wood_style else 0.0, true)
		piece.position = Vector3(x_off, 0.0, -0.92 if wood_style else 0.0)
		group.add_child(piece)


static func _build_terrace_training_pad(parent: Node3D, dummy_pos: Vector3, mat_stone: Material) -> void:
	var tg: Node3D = Node3D.new()
	tg.name = "TrainingGroundsProps"
	tg.position = dummy_pos
	parent.add_child(tg)

	var rack: Node3D = KenneyAssets.instantiate(PACK_ARENA, "weapon-rack", 1.9, 90.0, true)
	rack.name = "WeaponRack"
	rack.position = Vector3(2.4, 0.0, -2.5)
	KenneyAssets.add_collision_box(rack)
	tg.add_child(rack)

	var pad: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_cylinder(1.5, 1.6, 0.04, 12), mat_stone, "TrainingPad", GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	pad.position = Vector3(0.0, 0.02, 0.0)
	tg.add_child(pad)


static func _build_blacksmith_patio(
	parent: Node3D,
	pos: Vector3,
	mat_stone_dark: Material,
	mat_wood: Material,
	mat_ember_glow: Material,
	lantern_lights: Array[OmniLight3D]
) -> void:
	var patio: Node3D = Node3D.new()
	patio.name = "BlacksmithWorkshop"
	patio.position = pos
	parent.add_child(patio)

	# Outdoor glowing forge chimney/hearth + barrels & weapon rack beside Blacksmith Flint
	var forge_base: Node3D = KenneyAssets.instantiate(PACK_TOWN, "chimney-base", 2.1, 0.0, true)
	forge_base.position = Vector3(-1.4, 0.0, -0.4)
	KenneyAssets.add_collision_box(forge_base)
	patio.add_child(forge_base)
	add_visual_box(patio, "ForgeEmbers", Vector3(-1.4, 0.72, 0.28), Vector3(0.85, 0.35, 0.25), mat_ember_glow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)

	var forge_light: OmniLight3D = OmniLight3D.new()
	forge_light.name = "ForgeLight"
	forge_light.position = Vector3(-1.2, 1.2, 0.6)
	forge_light.light_color = Color(1.0, 0.56, 0.22)
	forge_light.light_energy = 1.6
	forge_light.omni_range = 7.5
	forge_light.shadow_enabled = false
	patio.add_child(forge_light)
	lantern_lights.append(forge_light)

	var rack: Node3D = KenneyAssets.instantiate(PACK_ARENA, "weapon-rack", 1.75, 0.0, true)
	rack.position = Vector3(-1.6, 0.0, 1.8)
	KenneyAssets.add_collision_box(rack)
	patio.add_child(rack)

	var barrel: Node3D = KenneyAssets.instantiate(PACK_DUNGEON, "barrel", 1.6, 0.0, true)
	barrel.position = Vector3(0.4, 0.0, -0.8)
	KenneyAssets.add_collision_box(barrel)
	patio.add_child(barrel)

	# Anvil base at world (27.5, 1.4, -8.5)
	add_static_box(patio, "AnvilPedestal", Vector3(0.5, 0.28, 0.3), Vector3(0.75, 0.56, 0.75), mat_wood)
	add_visual_box(patio, "AnvilIronTop", Vector3(0.5, 0.68, 0.3), Vector3(0.70, 0.28, 0.40), mat_stone_dark)


static func _build_stitching_patio(parent: Node3D, pos: Vector3, _mat_wood_light: Material) -> void:
	var shop: Node3D = Node3D.new()
	shop.name = "TailorAndStitchingShop"
	shop.position = pos
	parent.add_child(shop)

	var stall: Node3D = KenneyAssets.instantiate(PACK_TOWN, "stall-red", 2.0, 90.0, true)
	stall.name = "TailorCanopyStall"
	stall.position = Vector3(0.2, 0.0, 0.0)
	KenneyAssets.tint_materials(stall, Color(0.58, 0.38, 0.84), 0.55)
	KenneyAssets.add_collision_box(stall)
	shop.add_child(stall)

	var man: Node3D = KenneyAssets.instantiate(PACK_SHOP, "mannequin", 2.0, -90.0, true)
	man.name = "DressMannequin"
	man.position = Vector3(-0.6, 0.0, 1.5)
	shop.add_child(man)

	var rack: Node3D = KenneyAssets.instantiate(PACK_SHOP, "clothing-rack", 1.85, 0.0, true)
	rack.name = "GarmentRack"
	rack.position = Vector3(-1.4, 0.0, -1.2)
	KenneyAssets.add_collision_box(rack)
	shop.add_child(rack)


static func _build_starting_home_exterior_entry(
	parent: Node3D,
	pos: Vector3,
	mat_window_glow: Material,
	mat_lantern_glow: Material,
	lantern_lights: Array[OmniLight3D]
) -> void:
	var wing: Node3D = Node3D.new()
	wing.name = "StartingHomeExteriorEntry"
	wing.position = pos
	parent.add_child(wing)

	var stairs: Node3D = KenneyAssets.instantiate(PACK_TOWN, "stairs-wood-handrail", 1.65, 90.0, true)
	stairs.name = "ExteriorInnStairs"
	stairs.position = Vector3(0.0, 0.0, 0.4)
	wing.add_child(stairs)

	var porch_arch: Node3D = KenneyAssets.instantiate(PACK_TOWN, "wall-wood-doorway-round", 1.85, -90.0, true)
	porch_arch.name = "StartingHomeDoorway"
	porch_arch.position = Vector3(0.0, 0.0, 0.9)
	wing.add_child(porch_arch)

	build_enterable_door_accent(wing, Vector3(0.0, 0.0, 1.8), mat_window_glow, mat_lantern_glow, lantern_lights, Color(0.95, 0.78, 0.36))


static func _build_tavern_dining_set(parent: Node3D, pos: Vector3) -> void:
	var set_node: Node3D = Node3D.new()
	set_node.name = "InnPorchDining"
	set_node.position = pos
	parent.add_child(set_node)

	var tbl: Node3D = KenneyAssets.instantiate(PACK_FURNITURE, "tableCrossCloth", 2.2, 0.0, true)
	KenneyAssets.add_collision_box(tbl)
	set_node.add_child(tbl)

	var chair_a: Node3D = KenneyAssets.instantiate(PACK_FURNITURE, "chairCushion", 2.1, 90.0, true)
	chair_a.position = Vector3(-1.1, 0.0, 0.2)
	set_node.add_child(chair_a)

	var mug: Node3D = KenneyAssets.instantiate(PACK_FOOD, "mug", 1.6, 0.0, false)
	mug.position = Vector3(0.1, 0.78, -0.1)
	set_node.add_child(mug)


static func _build_notice_board(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	mat_wood: Material,
	mat_accent: Material
) -> void:
	var board: Node3D = Node3D.new()
	board.name = node_name
	board.position = pos
	parent.add_child(board)

	var sign_prop: Node3D = KenneyAssets.instantiate(PACK_PLATFORMER, "sign", 2.1, 0.0, true)
	KenneyAssets.add_collision_box(sign_prop)
	board.add_child(sign_prop)
	add_visual_box(board, "GuildCrest", Vector3(0.0, 1.45, 0.16), Vector3(0.42, 0.26, 0.06), mat_accent)
	add_visual_box(board, "BoardTrim", Vector3(0.0, 1.15, 0.10), Vector3(1.1, 0.08, 0.08), mat_wood)


static func _build_home_plot(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	nx: int,
	nz: int,
	floors: int,
	tile: float,
	roof_tint: Color,
	tier_style: String,
	mat_window_glow: Material,
	mat_lantern_glow: Material,
	lantern_lights: Array[OmniLight3D]
) -> void:
	var plot: Node3D = Node3D.new()
	plot.name = node_name
	plot.position = pos
	parent.add_child(plot)

	build_kenney_building(plot, "Residence", Vector3.ZERO, nx, nz, floors, tile, {
		"roof_tint": roof_tint,
		"wall_tint": Color(0.96, 0.89, 0.78),
		"has_door": false,
		"door_glow": mat_window_glow,
		"lantern_lights": lantern_lights,
		"emissive_mat": mat_lantern_glow,
	})

	var total_w: float = float(nx) * tile
	var total_d: float = float(nz) * tile
	var half_w: float = total_w * 0.5 + 1.0
	var yard_d: float = 3.2
	var mat_grass: StandardMaterial3D = MeshFactory.make_foliage_material(Color(0.36, 0.66, 0.28))
	add_visual_box(plot, "GardenLawn", Vector3(0.0, 0.02, total_d * 0.5 + yard_d * 0.5), Vector3(half_w * 2.0, 0.04, yard_d), mat_grass, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)

	# Garden fences with open gate at center
	var gate_half: float = 1.05
	var wing_w: float = maxf(0.8, half_w - gate_half)
	_build_kenney_fence_run(plot, "FenceFrontW", Vector3(-gate_half - wing_w * 0.5, 0.0, total_d * 0.5 + yard_d), wing_w, true, true)
	_build_kenney_fence_run(plot, "FenceFrontE", Vector3(gate_half + wing_w * 0.5, 0.0, total_d * 0.5 + yard_d), wing_w, true, true)

	var shrub: Node3D = KenneyAssets.instantiate(PACK_TOWN, "hedge", 1.8, -90.0, true)
	shrub.position = Vector3(-half_w + 1.0, 0.0, total_d * 0.5 + 0.6)
	plot.add_child(shrub)

	if tier_style == "townhouse" or tier_style == "manor":
		var bench: Node3D = KenneyAssets.instantiate(PACK_TOWN, "stall-bench", 2.0, 90.0, true)
		bench.position = Vector3(half_w - 1.1, 0.0, total_d * 0.5 + 1.2)
		plot.add_child(bench)
	if tier_style == "manor":
		var fount: Node3D = KenneyAssets.instantiate(PACK_TOWN, "fountain-round", 1.05, 0.0, true)
		fount.position = Vector3(-half_w + 1.5, 0.0, total_d * 0.5 + 1.9)
		plot.add_child(fount)


static func _build_lantern_brazier(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	_mat_iron: Material,
	mat_flame: Material,
	lantern_lights: Array[OmniLight3D]
) -> void:
	var brazier: Node3D = Node3D.new()
	brazier.name = node_name
	brazier.position = pos
	parent.add_child(brazier)

	var col: Node3D = KenneyAssets.instantiate(PACK_ARENA, "column", 1.35, 0.0, true)
	KenneyAssets.add_collision_box(col)
	brazier.add_child(col)

	var flame: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_cone(0.32, 0.48, 6), mat_flame, "Flame", GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	flame.position = Vector3(0.0, 1.48, 0.0)
	brazier.add_child(flame)

	var omni: OmniLight3D = OmniLight3D.new()
	omni.name = "BrazierLight"
	omni.position = Vector3(0.0, 1.65, 0.0)
	omni.light_color = Color(1.0, 0.72, 0.36)
	omni.light_energy = 1.45
	omni.omni_range = 8.0
	omni.shadow_enabled = false
	brazier.add_child(omni)
	lantern_lights.append(omni)


static func _build_backdrop_tower(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	sc: float,
	style: String,
	roof_tint: Color
) -> void:
	var tw: Node3D = Node3D.new()
	tw.name = node_name
	tw.position = pos
	parent.add_child(tw)

	if style == "hex":
		var base: Node3D = KenneyAssets.instantiate(PACK_CASTLE, "tower-hexagon-base", sc, 0.0, true)
		tw.add_child(base)
		var mid: Node3D = KenneyAssets.instantiate(PACK_CASTLE, "tower-hexagon-mid", sc, 0.0, false)
		mid.position = Vector3(0.0, sc * 1.25, 0.0)
		tw.add_child(mid)
		var top: Node3D = KenneyAssets.instantiate(PACK_CASTLE, "tower-hexagon-roof", sc, 0.0, false)
		top.position = Vector3(0.0, sc * 1.70, 0.0)
		KenneyAssets.tint_materials(top, roof_tint, 0.50)
		tw.add_child(top)
	else:
		var base: Node3D = KenneyAssets.instantiate(PACK_CASTLE, "tower-square-base", sc, 0.0, true)
		tw.add_child(base)
		var mid: Node3D = KenneyAssets.instantiate(PACK_CASTLE, "tower-square-mid-windows", sc, 0.0, false)
		mid.position = Vector3(0.0, sc * 1.0, 0.0)
		tw.add_child(mid)
		var roof: Node3D = KenneyAssets.instantiate(PACK_CASTLE, "tower-square-top-roof-high-windows", sc, 0.0, false)
		roof.position = Vector3(0.0, sc * 2.0, 0.0)
		KenneyAssets.tint_materials(roof, roof_tint, 0.50)
		tw.add_child(roof)
