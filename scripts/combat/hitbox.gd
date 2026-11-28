class_name Hitbox
extends Area3D
## Active melee/AoE Hitbox on LAYER_HITBOX monitoring LAYER_HURTBOX.
## Supports timed active frames and per-swing hit-list deduplication.

signal hit_confirmed(target_actor: Node3D, result: CombatTypes.DamageResult)

var owner_actor: Node3D = null
var active_packet: CombatTypes.DamagePacket = null
var active_attacker_stats: Dictionary = {}

var _active_remaining: float = 0.0
var _hit_actor_ids: Array[int] = []
var _default_knockback_strength: float = 5.0


func _init() -> void:
	collision_layer = Terms.LAYER_HITBOX
	collision_mask = Terms.LAYER_HURTBOX
	monitoring = false
	monitorable = false


func _ready() -> void:
	if owner_actor == null and get_parent() is Node3D:
		owner_actor = get_parent() as Node3D
	_ensure_collision_shape(Vector3(1.6, 1.2, 1.8))
	if not area_entered.is_connected(_on_area_entered):
		area_entered.connect(_on_area_entered)


func set_owner_actor(actor: Node3D) -> void:
	owner_actor = actor


func configure_box(size: Vector3, offset: Vector3 = Vector3(0.0, 0.8, -1.0)) -> void:
	var shape_node: CollisionShape3D = _ensure_collision_shape(size)
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape_node.shape = box
	shape_node.position = offset


func configure_sphere(radius: float, offset: Vector3 = Vector3(0.0, 0.8, 0.0)) -> void:
	var shape_node: CollisionShape3D = _ensure_collision_shape(Vector3.ONE * radius * 2.0)
	var sphere: SphereShape3D = SphereShape3D.new()
	sphere.radius = radius
	shape_node.shape = sphere
	shape_node.position = offset


func _ensure_collision_shape(default_size: Vector3) -> CollisionShape3D:
	for child: Node in get_children():
		if child is CollisionShape3D:
			return child as CollisionShape3D
	var shape_node: CollisionShape3D = CollisionShape3D.new()
	shape_node.name = "HitboxShape"
	var box: BoxShape3D = BoxShape3D.new()
	box.size = default_size
	shape_node.shape = box
	shape_node.position = Vector3(0.0, 0.8, -1.0)
	add_child(shape_node)
	return shape_node


func activate(
	packet: CombatTypes.DamagePacket,
	duration: float = 0.18,
	attacker_stats: Dictionary = {},
	p_owner: Node3D = null,
	knockback_strength: float = 5.0
) -> void:
	if p_owner != null:
		owner_actor = p_owner
	elif owner_actor == null and get_parent() is Node3D:
		owner_actor = get_parent() as Node3D

	active_packet = packet
	active_attacker_stats = attacker_stats
	_default_knockback_strength = knockback_strength
	_active_remaining = maxf(0.02, duration)
	_hit_actor_ids.clear()
	monitoring = true
	_scan_overlaps()


func deactivate() -> void:
	_active_remaining = 0.0
	monitoring = false
	_hit_actor_ids.clear()


func is_active() -> bool:
	return monitoring and _active_remaining > 0.0


func _physics_process(delta: float) -> void:
	if not monitoring:
		return
	_scan_overlaps()
	_active_remaining -= delta
	if _active_remaining <= 0.0:
		deactivate()


func _scan_overlaps() -> void:
	if not monitoring or active_packet == null:
		return
	for area: Area3D in get_overlapping_areas():
		_try_hit_area(area)


func _on_area_entered(area: Area3D) -> void:
	if monitoring:
		_try_hit_area(area)


func _try_hit_area(area: Area3D) -> void:
	if active_packet == null or not (area is Hurtbox) or area.is_queued_for_deletion():
		return
	var hurtbox: Hurtbox = area as Hurtbox
	var target_actor: Node3D = hurtbox.get_owner_actor()
	if target_actor == null or not is_instance_valid(target_actor) or target_actor.is_queued_for_deletion():
		return
	if owner_actor != null and target_actor == owner_actor:
		return

	var target_id: int = CombatResolver.get_actor_id(target_actor)
	if target_id in _hit_actor_ids:
		return
	_hit_actor_ids.append(target_id)

	var per_target_packet: CombatTypes.DamagePacket = _clone_packet_for_target(active_packet, target_actor)
	var result: CombatTypes.DamageResult = hurtbox.receive_hit(per_target_packet, active_attacker_stats, owner_actor)
	hit_confirmed.emit(target_actor, result)


func _clone_packet_for_target(src: CombatTypes.DamagePacket, target_actor: Node3D) -> CombatTypes.DamagePacket:
	var pkt: CombatTypes.DamagePacket = CombatTypes.DamagePacket.new()
	pkt.attacker_id = src.attacker_id
	pkt.attacker_team = src.attacker_team
	pkt.combat_category = src.combat_category
	pkt.damage_type = src.damage_type
	pkt.base_amount = src.base_amount
	pkt.crit_chance = src.crit_chance
	pkt.crit_multiplier = src.crit_multiplier
	pkt.status_effects = src.status_effects.duplicate()
	pkt.allow_friendly_fire = src.allow_friendly_fire
	pkt.is_healing = src.is_healing
	pkt.source_ability_id = src.source_ability_id

	var target_pos: Vector3 = target_actor.global_position if target_actor.is_inside_tree() else target_actor.position
	pkt.hit_position = target_pos + Vector3(0.0, 0.85, 0.0)

	if src.knockback != Vector3.ZERO:
		pkt.knockback = src.knockback
	elif owner_actor != null:
		var owner_pos: Vector3 = owner_actor.global_position if owner_actor.is_inside_tree() else owner_actor.position
		var push_dir: Vector3 = target_pos - owner_pos
		push_dir.y = 0.0
		if push_dir.length_squared() > 0.001:
			pkt.knockback = push_dir.normalized() * _default_knockback_strength
		else:
			pkt.knockback = Vector3.FORWARD * _default_knockback_strength
	return pkt
