class_name CombatProjectile
extends Area3D
## Stylized low-poly combat projectile (arrow, wind_bolt, frost_lance, enemy_thorn).
## Collides with LAYER_WORLD and LAYER_HURTBOX, resolves via CombatResolver,
## spawns restrained VFX, and frees cleanly.

var visual_style: String = "wind_bolt"
var velocity: Vector3 = Vector3.ZERO
var max_lifetime: float = 2.5
var max_distance: float = 14.0
var packet: CombatTypes.DamagePacket = null
var attacker_stats: Dictionary = {}
var owner_actor: Node3D = null
var pierce_count: int = 0

var _hit_actor_ids: Array[int] = []
var _traveled: float = 0.0
var _age: float = 0.0
var _finished: bool = false
var _visual_built: bool = false


func _init() -> void:
	collision_layer = Terms.LAYER_HITBOX
	collision_mask = Terms.LAYER_WORLD | Terms.LAYER_HURTBOX
	monitoring = true
	monitorable = false


func _ready() -> void:
	_ensure_collision_shape()
	if not _visual_built:
		_build_visual()
	if not area_entered.is_connected(_on_area_entered):
		area_entered.connect(_on_area_entered)
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)


func setup(
	p_style: String,
	p_origin: Vector3,
	p_dir: Vector3,
	p_speed: float,
	p_packet: CombatTypes.DamagePacket,
	p_attacker_stats: Dictionary = {},
	p_owner: Node3D = null,
	p_max_distance: float = 12.0,
	p_pierce_count: int = 0
) -> void:
	visual_style = p_style
	packet = p_packet
	attacker_stats = p_attacker_stats
	owner_actor = p_owner
	max_distance = maxf(1.0, p_max_distance)
	pierce_count = p_pierce_count

	var flat_dir: Vector3 = p_dir
	flat_dir.y = 0.0
	if flat_dir.length_squared() < 0.0001:
		flat_dir = Vector3.FORWARD
	flat_dir = flat_dir.normalized()
	velocity = flat_dir * p_speed

	if is_inside_tree():
		global_position = p_origin
	else:
		position = p_origin
	rotation.y = atan2(-flat_dir.x, -flat_dir.z)

	_ensure_collision_shape()
	_build_visual()


func _ensure_collision_shape() -> void:
	for child: Node in get_children():
		if child is CollisionShape3D:
			return
	var shape_node: CollisionShape3D = CollisionShape3D.new()
	shape_node.name = "ProjectileShape"
	var sphere: SphereShape3D = SphereShape3D.new()
	sphere.radius = 0.35
	shape_node.shape = sphere
	add_child(shape_node)


func _build_visual() -> void:
	if _visual_built:
		return
	_visual_built = true

	var root: Node3D = Node3D.new()
	root.name = "Visual"
	add_child(root)

	match visual_style:
		"arrow":
			var shaft: MeshInstance3D = MeshFactory.make_mesh_instance(
				MeshFactory.create_cylinder(0.03, 0.03, 0.72, 6),
				MeshFactory.make_wood_material(Color(0.58, 0.40, 0.24)),
				"Shaft"
			)
			shaft.rotation.x = deg_to_rad(90.0)
			root.add_child(shaft)

			var head: MeshInstance3D = MeshFactory.make_mesh_instance(
				MeshFactory.create_cone(0.08, 0.18, 4),
				MeshFactory.make_matte_material(Color(0.84, 0.86, 0.90), 0.35, 0.3),
				"Tip"
			)
			head.rotation.x = deg_to_rad(-90.0)
			head.position = Vector3(0.0, 0.0, -0.40)
			root.add_child(head)

			var fletch: MeshInstance3D = MeshFactory.make_mesh_instance(
				MeshFactory.create_box(Vector3(0.14, 0.02, 0.18)),
				MeshFactory.make_matte_material(Color(0.92, 0.34, 0.24)),
				"Fletching"
			)
			fletch.position = Vector3(0.0, 0.0, 0.30)
			root.add_child(fletch)

		"frost_lance":
			var ice_mat: StandardMaterial3D = MeshFactory.make_emissive_material(Color(0.55, 0.90, 1.0), 1.4, 0.25)
			var lance: MeshInstance3D = MeshFactory.make_mesh_instance(
				MeshFactory.create_cone(0.14, 0.90, 6),
				ice_mat,
				"IceSpear"
			)
			lance.rotation.x = deg_to_rad(-90.0)
			root.add_child(lance)

			var shard: MeshInstance3D = MeshFactory.make_mesh_instance(
				MeshFactory.create_box(Vector3(0.24, 0.06, 0.24)),
				ice_mat,
				"Collar"
			)
			shard.rotation.y = deg_to_rad(45.0)
			shard.position = Vector3(0.0, 0.0, 0.20)
			root.add_child(shard)

		"enemy_thorn":
			var thorn_mat: StandardMaterial3D = MeshFactory.make_matte_material(Color(0.46, 0.22, 0.38), 0.72)
			var thorn: MeshInstance3D = MeshFactory.make_mesh_instance(
				MeshFactory.create_cone(0.11, 0.56, 5),
				thorn_mat,
				"Thorn"
			)
			thorn.rotation.x = deg_to_rad(-90.0)
			root.add_child(thorn)

		_: # "wind_bolt"
			var wind_mat: StandardMaterial3D = MeshFactory.make_emissive_material(Color(0.54, 0.94, 0.76), 1.35, 0.3)
			var core: MeshInstance3D = MeshFactory.make_mesh_instance(
				MeshFactory.create_cone(0.16, 0.72, 6),
				wind_mat,
				"WindBolt"
			)
			core.rotation.x = deg_to_rad(-90.0)
			root.add_child(core)

			var wing: MeshInstance3D = MeshFactory.make_mesh_instance(
				MeshFactory.create_box(Vector3(0.42, 0.04, 0.22)),
				wind_mat,
				"WindFin"
			)
			wing.position = Vector3(0.0, 0.0, 0.14)
			root.add_child(wing)


func _physics_process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	if _finished:
		return

	var move_vec: Vector3 = velocity * delta
	if is_inside_tree():
		global_position += move_vec
	else:
		position += move_vec
	_traveled += move_vec.length()
	_age += delta

	if _age >= max_lifetime or _traveled >= max_distance:
		_finish_and_free()


func _on_area_entered(area: Area3D) -> void:
	if _finished or packet == null or not (area is Hurtbox) or area.is_queued_for_deletion():
		return

	var hurtbox: Hurtbox = area as Hurtbox
	var target_actor: Node3D = hurtbox.get_owner_actor()
	if target_actor == null or not is_instance_valid(target_actor) or target_actor.is_queued_for_deletion():
		return
	var valid_owner: Node3D = owner_actor if (owner_actor != null and is_instance_valid(owner_actor) and not owner_actor.is_queued_for_deletion()) else null
	if valid_owner != null and target_actor == valid_owner:
		return

	var target_team: Terms.Team = CombatResolver.get_actor_team(target_actor)
	if packet.attacker_team == target_team and not packet.allow_friendly_fire:
		return

	var target_id: int = CombatResolver.get_actor_id(target_actor)
	if target_id in _hit_actor_ids:
		return
	_hit_actor_ids.append(target_id)

	var pos: Vector3 = global_position if is_inside_tree() else position
	packet.hit_position = pos
	if packet.knockback == Vector3.ZERO and velocity.length_squared() > 0.01:
		packet.knockback = velocity.normalized() * 4.5

	var result: CombatTypes.DamageResult = hurtbox.receive_hit(packet, attacker_stats, valid_owner)
	_spawn_impact_vfx(pos, result.was_crit)

	if pierce_count > 0:
		pierce_count -= 1
	else:
		_finish_and_free()


func _on_body_entered(body: Node) -> void:
	if _finished:
		return
	var valid_owner: Node3D = owner_actor if (owner_actor != null and is_instance_valid(owner_actor) and not owner_actor.is_queued_for_deletion()) else null
	if valid_owner != null and body == valid_owner:
		return
	var pos: Vector3 = global_position if is_inside_tree() else position
	_spawn_impact_vfx(pos, false)
	_finish_and_free()


func _spawn_impact_vfx(pos: Vector3, is_crit: bool) -> void:
	if not is_inside_tree():
		return
	var parent_node: Node = get_tree().current_scene if get_tree().current_scene != null else get_parent()
	if parent_node == null:
		return
	var color: Color = Terms.damage_type_color(packet.damage_type) if packet != null else Color.WHITE
	CombatVFX.spawn_hit_spark(parent_node, pos, color, is_crit)


func _finish_and_free() -> void:
	if _finished:
		return
	_finished = true
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	queue_free()
