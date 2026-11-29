class_name MeshFactory
extends RefCounted
## Static factory helpers for stylized low-poly 3D meshes and cozy materials
## (matte stone/wood/foliage, emissive lanterns, translucent canal water).


static func make_matte_material(
	color: Color,
	roughness: float = 0.88,
	metallic: float = 0.0
) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	return mat


static func make_emissive_material(
	color: Color,
	emission_energy: float = 1.8,
	roughness: float = 0.45
) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = emission_energy
	return mat


static func make_water_material(
	color: Color = Color(0.24, 0.58, 0.72, 0.82)
) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.14
	mat.metallic = 0.05
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return mat


static func make_stone_material(
	color: Color = Color(0.75, 0.71, 0.64)
) -> StandardMaterial3D:
	return make_matte_material(color, 0.92, 0.0)


static func make_wood_material(
	color: Color = Color(0.49, 0.33, 0.21)
) -> StandardMaterial3D:
	return make_matte_material(color, 0.86, 0.0)


static func make_foliage_material(
	color: Color = Color(0.32, 0.62, 0.28)
) -> StandardMaterial3D:
	return make_matte_material(color, 0.84, 0.0)


static func make_metal_material(
	color: Color = Color(0.68, 0.72, 0.78),
	roughness: float = 0.36,
	metallic: float = 0.65
) -> StandardMaterial3D:
	return make_matte_material(color, roughness, metallic)


static func make_glass_material(
	color: Color = Color(0.74, 0.88, 0.98, 0.55)
) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.08
	mat.metallic = 0.1
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return mat


static func create_box(size: Vector3) -> BoxMesh:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	return mesh


static func create_cylinder(
	radius_top: float,
	radius_bottom: float,
	height: float,
	radial_segments: int = 8
) -> CylinderMesh:
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = radius_top
	mesh.bottom_radius = radius_bottom
	mesh.height = height
	mesh.radial_segments = radial_segments
	mesh.rings = 1
	return mesh


static func create_sphere(
	radius: float,
	radial_segments: int = 10,
	rings: int = 6
) -> SphereMesh:
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = radial_segments
	mesh.rings = rings
	return mesh


static func create_capsule(
	radius: float,
	height: float,
	radial_segments: int = 8,
	rings: int = 4
) -> CapsuleMesh:
	var mesh: CapsuleMesh = CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = radial_segments
	mesh.rings = rings
	return mesh


static func create_cone(
	radius: float,
	height: float,
	radial_segments: int = 8
) -> CylinderMesh:
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = 0.0
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = radial_segments
	mesh.rings = 1
	return mesh


static func create_prism_roof(width: float, height: float, depth: float) -> ArrayMesh:
	var hw: float = width * 0.5
	var hd: float = depth * 0.5

	# Triangular gable cross-section along X/Y, extruded along Z
	var fl: Vector3 = Vector3(-hw, 0.0, hd)
	var fr: Vector3 = Vector3(hw, 0.0, hd)
	var ft: Vector3 = Vector3(0.0, height, hd)
	var bl: Vector3 = Vector3(-hw, 0.0, -hd)
	var br: Vector3 = Vector3(hw, 0.0, -hd)
	var bt: Vector3 = Vector3(0.0, height, -hd)

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Front gable
	_add_flat_tri(st, fl, fr, ft)
	# Back gable
	_add_flat_tri(st, br, bl, bt)
	# Left roof slope
	_add_flat_tri(st, bl, fl, ft)
	_add_flat_tri(st, bl, ft, bt)
	# Right roof slope
	_add_flat_tri(st, fr, br, bt)
	_add_flat_tri(st, fr, bt, ft)
	# Bottom cap
	_add_flat_tri(st, bl, br, fr)
	_add_flat_tri(st, bl, fr, fl)

	return st.commit()


static func _add_flat_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	# Godot 4 uses CW front-face winding; (b - a) x (c - a) gives outward normal for a, c, b order.
	var normal: Vector3 = (b - a).cross(c - a).normalized()
	st.set_normal(normal)
	st.add_vertex(a)
	st.set_normal(normal)
	st.add_vertex(c)
	st.set_normal(normal)
	st.add_vertex(b)


static func make_mesh_instance(
	mesh: Mesh,
	material: Material = null,
	node_name: String = "Mesh",
	cast_shadow: GeometryInstance3D.ShadowCastingSetting = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.cast_shadow = cast_shadow
	if material != null:
		mi.material_override = material
	return mi
