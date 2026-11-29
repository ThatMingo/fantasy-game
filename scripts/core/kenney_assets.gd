class_name KenneyAssets
extends RefCounted
## Cached loader and placement helpers for Kenney 3D GLB/GLTF asset packs.
## Supports both "Models/GLB format" and "Models/GLTF format" directories,
## graceful fallback on missing assets, shadow setup, AABB ground-snapping,
## and physics collision generation on LAYER_WORLD.

const PACK_ROOT: String = "res://assets/kenney"

const PACK_ALIASES: Dictionary = {
	"castle": "kenney_castle-kit",
	"castle-kit": "kenney_castle-kit",
	"kenney_castle-kit": "kenney_castle-kit",
	"cube-pets": "kenney_cube-pets_1.0",
	"pets": "kenney_cube-pets_1.0",
	"kenney_cube-pets_1.0": "kenney_cube-pets_1.0",
	"fantasy-town": "kenney_fantasy-town-kit_2.0",
	"fantasy_town": "kenney_fantasy-town-kit_2.0",
	"town": "kenney_fantasy-town-kit_2.0",
	"kenney_fantasy-town-kit_2.0": "kenney_fantasy-town-kit_2.0",
	"food": "kenney_food-kit",
	"food-kit": "kenney_food-kit",
	"kenney_food-kit": "kenney_food-kit",
	"furniture": "kenney_furniture-kit",
	"furniture-kit": "kenney_furniture-kit",
	"kenney_furniture-kit": "kenney_furniture-kit",
	"mini-arena": "kenney_mini-arena",
	"arena": "kenney_mini-arena",
	"kenney_mini-arena": "kenney_mini-arena",
	"mini-characters": "kenney_mini-characters",
	"characters": "kenney_mini-characters",
	"kenney_mini-characters": "kenney_mini-characters",
	"mini-dungeon": "kenney_mini-dungeon",
	"dungeon": "kenney_mini-dungeon",
	"kenney_mini-dungeon": "kenney_mini-dungeon",
	"mini-forest": "kenney_mini-forest_1.0",
	"forest": "kenney_mini-forest_1.0",
	"kenney_mini-forest_1.0": "kenney_mini-forest_1.0",
	"mini-shop": "kenney_mini-shop_2.1",
	"shop": "kenney_mini-shop_2.1",
	"kenney_mini-shop_2.1": "kenney_mini-shop_2.1",
	"platformer": "kenney_platformer-kit",
	"platformer-kit": "kenney_platformer-kit",
	"kenney_platformer-kit": "kenney_platformer-kit",
}

const FORMAT_SUBDIRS: Array[String] = [
	"Models/GLB format",
	"Models/GLTF format",
	"Models",
]

static var _scene_cache: Dictionary = {} # res_path (String) -> PackedScene
static var _resolved_path_cache: Dictionary = {} # "pack::filename" -> res_path (String)
static var _missing_warned: Dictionary = {} # "pack::filename" -> bool


static func resolve_pack_folder(pack: String) -> String:
	var key: String = pack.strip_edges()
	if PACK_ALIASES.has(key):
		return str(PACK_ALIASES[key])
	var lower: String = key.to_lower()
	if PACK_ALIASES.has(lower):
		return str(PACK_ALIASES[lower])
	return key


static func resolve_model_path(pack: String, filename: String) -> String:
	var cache_key: String = "%s::%s" % [pack, filename]
	if _resolved_path_cache.has(cache_key):
		return str(_resolved_path_cache[cache_key])

	var folder: String = resolve_pack_folder(pack)
	var clean_name: String = filename.strip_edges()
	var name_candidates: Array[String] = []
	if clean_name.ends_with(".glb") or clean_name.ends_with(".gltf"):
		name_candidates.append(clean_name)
	else:
		name_candidates.append(clean_name + ".glb")
		name_candidates.append(clean_name + ".gltf")

	for subdir: String in FORMAT_SUBDIRS:
		for candidate_name: String in name_candidates:
			var res_path: String = "%s/%s/%s/%s" % [PACK_ROOT, folder, subdir, candidate_name]
			if ResourceLoader.exists(res_path) or FileAccess.file_exists(res_path):
				_resolved_path_cache[cache_key] = res_path
				return res_path

	return ""


static func load_model(pack: String, filename: String) -> PackedScene:
	var res_path: String = resolve_model_path(pack, filename)
	if res_path.is_empty():
		var warn_key: String = "%s::%s" % [pack, filename]
		if not _missing_warned.has(warn_key):
			_missing_warned[warn_key] = true
			push_warning("KenneyAssets: Model not found: pack='%s', filename='%s'" % [pack, filename])
		return null

	if _scene_cache.has(res_path):
		return _scene_cache[res_path] as PackedScene

	var packed: PackedScene = null
	if ResourceLoader.exists(res_path):
		packed = ResourceLoader.load(res_path) as PackedScene

	# Fallback to runtime GLTFDocument loading if Godot has not imported the GLB yet.
	if packed == null and FileAccess.file_exists(res_path):
		var gltf_doc: GLTFDocument = GLTFDocument.new()
		var gltf_state: GLTFState = GLTFState.new()
		var abs_path: String = ProjectSettings.globalize_path(res_path)
		var err: Error = gltf_doc.append_from_file(abs_path, gltf_state)
		if err == OK:
			var gen_root: Node = gltf_doc.generate_scene(gltf_state)
			if gen_root != null:
				packed = PackedScene.new()
				var pack_err: Error = packed.pack(gen_root)
				gen_root.queue_free()
				if pack_err != OK:
					packed = null

	if packed != null:
		_scene_cache[res_path] = packed
	else:
		var warn_key: String = "%s::%s" % [pack, filename]
		if not _missing_warned.has(warn_key):
			_missing_warned[warn_key] = true
			push_warning("KenneyAssets: Failed to load PackedScene at '%s'" % res_path)
	return packed


static func instantiate(
	pack: String,
	filename: String,
	scale_factor: float = 1.0,
	y_rot_deg: float = 0.0,
	snap_to_ground: bool = false,
	cast_shadow: GeometryInstance3D.ShadowCastingSetting = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
) -> Node3D:
	var base_name: String = filename.get_file().get_basename()
	var wrapper: Node3D = Node3D.new()
	wrapper.name = base_name if not base_name.is_empty() else "KenneyProp"
	wrapper.rotation_degrees.y = y_rot_deg

	var packed: PackedScene = load_model(pack, filename)
	if packed == null:
		wrapper.set_meta("missing_model", true)
		return wrapper

	var instance: Node = packed.instantiate()
	if not (instance is Node3D):
		if instance != null:
			instance.queue_free()
		wrapper.set_meta("missing_model", true)
		return wrapper

	var model_root: Node3D = instance as Node3D
	model_root.name = "Model"
	model_root.scale = Vector3.ONE * scale_factor
	wrapper.add_child(model_root)

	set_shadows_recursive(model_root, cast_shadow)

	if snap_to_ground:
		ground_children(wrapper, 0.0)

	return wrapper


static func set_shadows_recursive(
	node: Node,
	cast_shadow: GeometryInstance3D.ShadowCastingSetting = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
) -> void:
	if node == null:
		return
	if node is MeshInstance3D:
		(node as MeshInstance3D).cast_shadow = cast_shadow
	for child: Node in node.get_children():
		set_shadows_recursive(child, cast_shadow)


static func compute_local_aabb(node: Node3D) -> AABB:
	if node == null:
		return AABB()
	var result: AABB = AABB()
	var has_bounds: bool = false
	var stack: Array[Dictionary] = [{"node": node, "xform": Transform3D.IDENTITY}]

	while not stack.is_empty():
		var entry: Dictionary = stack.pop_back()
		var cur: Node = entry["node"] as Node
		var cur_xform: Transform3D = entry["xform"] as Transform3D

		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			if mi.mesh != null:
				var mesh_aabb: AABB = cur_xform * mi.mesh.get_aabb()
				if not has_bounds:
					result = mesh_aabb
					has_bounds = true
				else:
					result = result.merge(mesh_aabb)

		for child: Node in cur.get_children():
			var next_xform: Transform3D = cur_xform
			if child is Node3D:
				next_xform = cur_xform * (child as Node3D).transform
			stack.append({"node": child, "xform": next_xform})

	return result if has_bounds else AABB()


static func ground_children(wrapper: Node3D, target_local_y: float = 0.0) -> AABB:
	if wrapper == null:
		return AABB()
	var aabb: AABB = compute_local_aabb(wrapper)
	if aabb.size == Vector3.ZERO:
		return aabb
	var dy: float = target_local_y - aabb.position.y
	if absf(dy) > 0.0001:
		for child: Node in wrapper.get_children():
			if child is Node3D and not (child is StaticBody3D):
				(child as Node3D).position.y += dy
	return compute_local_aabb(wrapper)


static func snap_to_y(node: Node3D, target_world_y: float = 0.0) -> void:
	if node == null:
		return
	var aabb: AABB = compute_local_aabb(node)
	if aabb.size == Vector3.ZERO:
		node.position.y = target_world_y
		return
	node.position.y = target_world_y - aabb.position.y


static func add_collision_box(
	target: Node3D,
	collision_layer: int = Terms.LAYER_WORLD,
	shrink_margin: float = 0.02,
	min_size: Vector3 = Vector3(0.25, 0.25, 0.25)
) -> StaticBody3D:
	if target == null:
		return null
	var aabb: AABB = compute_local_aabb(target)
	if aabb.size == Vector3.ZERO:
		return null

	var box_size: Vector3 = Vector3(
		maxf(min_size.x, aabb.size.x - shrink_margin * 2.0),
		maxf(min_size.y, aabb.size.y - shrink_margin),
		maxf(min_size.z, aabb.size.z - shrink_margin * 2.0)
	)
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "CollisionBody"
	body.collision_layer = collision_layer
	body.collision_mask = 0

	var col: CollisionShape3D = CollisionShape3D.new()
	col.name = "CollisionShape"
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = box_size
	col.shape = shape
	col.position = aabb.position + aabb.size * 0.5
	body.add_child(col)
	target.add_child(body)
	return body


static func add_collision_trimesh(
	target: Node3D,
	collision_layer: int = Terms.LAYER_WORLD
) -> StaticBody3D:
	if target == null:
		return null
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "TrimeshCollisionBody"
	body.collision_layer = collision_layer
	body.collision_mask = 0

	var shape_count: int = 0
	var stack: Array[Dictionary] = [{"node": target, "xform": Transform3D.IDENTITY}]
	while not stack.is_empty():
		var entry: Dictionary = stack.pop_back()
		var cur: Node = entry["node"] as Node
		var cur_xform: Transform3D = entry["xform"] as Transform3D

		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			if mi.mesh != null:
				var trimesh: ConcavePolygonShape3D = mi.mesh.create_trimesh_shape()
				if trimesh != null:
					var col: CollisionShape3D = CollisionShape3D.new()
					col.name = "TrimeshShape_%d" % shape_count
					col.shape = trimesh
					col.transform = cur_xform
					body.add_child(col)
					shape_count += 1

		for child: Node in cur.get_children():
			var next_xform: Transform3D = cur_xform
			if child is Node3D:
				next_xform = cur_xform * (child as Node3D).transform
			stack.append({"node": child, "xform": next_xform})

	if shape_count == 0:
		body.queue_free()
		return null
	target.add_child(body)
	return body


static func add_collision_convex(
	target: Node3D,
	collision_layer: int = Terms.LAYER_WORLD,
	clean: bool = true,
	simplify: bool = false
) -> StaticBody3D:
	if target == null:
		return null
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "ConvexCollisionBody"
	body.collision_layer = collision_layer
	body.collision_mask = 0

	var shape_count: int = 0
	var stack: Array[Dictionary] = [{"node": target, "xform": Transform3D.IDENTITY}]
	while not stack.is_empty():
		var entry: Dictionary = stack.pop_back()
		var cur: Node = entry["node"] as Node
		var cur_xform: Transform3D = entry["xform"] as Transform3D

		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			if mi.mesh != null:
				var convex: ConvexPolygonShape3D = mi.mesh.create_convex_shape(clean, simplify)
				if convex != null:
					var col: CollisionShape3D = CollisionShape3D.new()
					col.name = "ConvexShape_%d" % shape_count
					col.shape = convex
					col.transform = cur_xform
					body.add_child(col)
					shape_count += 1

		for child: Node in cur.get_children():
			var next_xform: Transform3D = cur_xform
			if child is Node3D:
				next_xform = cur_xform * (child as Node3D).transform
			stack.append({"node": child, "xform": next_xform})

	if shape_count == 0:
		body.queue_free()
		return null
	target.add_child(body)
	return body


static func find_animation_player(node: Node) -> AnimationPlayer:
	if node == null:
		return null
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child: Node in node.get_children():
		var found: AnimationPlayer = find_animation_player(child)
		if found != null:
			return found
	return null


static func find_skeleton(node: Node) -> Skeleton3D:
	if node == null:
		return null
	if node is Skeleton3D:
		return node as Skeleton3D
	for child: Node in node.get_children():
		var found: Skeleton3D = find_skeleton(child)
		if found != null:
			return found
	return null


static func find_first_mesh_instance(node: Node) -> MeshInstance3D:
	if node == null:
		return null
	if node is MeshInstance3D:
		return node as MeshInstance3D
	for child: Node in node.get_children():
		var found: MeshInstance3D = find_first_mesh_instance(child)
		if found != null:
			return found
	return null


static func tint_materials(node: Node, tint_color: Color, blend: float = 0.35) -> void:
	if node == null:
		return
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			for surf_idx: int in range(mi.mesh.get_surface_count()):
				var src_mat: Material = mi.get_active_material(surf_idx)
				if src_mat is StandardMaterial3D:
					var dup: StandardMaterial3D = (src_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					dup.albedo_color = dup.albedo_color.lerp(tint_color, clampf(blend, 0.0, 1.0))
					mi.set_surface_override_material(surf_idx, dup)
	for child: Node in node.get_children():
		tint_materials(child, tint_color, blend)


static func clear_cache() -> void:
	_scene_cache.clear()
	_resolved_path_cache.clear()
	_missing_warned.clear()
