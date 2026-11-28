class_name Hurtbox
extends Area3D
## Receiving combat Area3D on LAYER_HURTBOX. Resolves incoming hits via
## CombatResolver, delegates damage/knockback/status to owner_actor, and emits
## EventBus combat signals.

signal hit_received(result: CombatTypes.DamageResult, packet: CombatTypes.DamagePacket)

var owner_actor: Node3D = null


func _init() -> void:
	collision_layer = Terms.LAYER_HURTBOX
	collision_mask = 0
	monitoring = false
	monitorable = true


func _ready() -> void:
	add_to_group("combat_hurtbox")
	if owner_actor == null and get_parent() is Node3D:
		owner_actor = get_parent() as Node3D
	_ensure_collision_shape(0.55, 1.4)


func set_owner_actor(actor: Node3D) -> void:
	owner_actor = actor


func get_owner_actor() -> Node3D:
	if owner_actor != null and is_instance_valid(owner_actor):
		return owner_actor
	if get_parent() is Node3D:
		owner_actor = get_parent() as Node3D
	return owner_actor


func configure_shape(radius: float, height: float, offset: Vector3 = Vector3(0.0, 0.75, 0.0)) -> void:
	var shape_node: CollisionShape3D = _ensure_collision_shape(radius, height)
	var capsule: CapsuleShape3D = CapsuleShape3D.new()
	capsule.radius = radius
	capsule.height = height
	shape_node.shape = capsule
	shape_node.position = offset


func _ensure_collision_shape(radius: float, height: float) -> CollisionShape3D:
	for child: Node in get_children():
		if child is CollisionShape3D:
			return child as CollisionShape3D
	var shape_node: CollisionShape3D = CollisionShape3D.new()
	shape_node.name = "HurtboxShape"
	var capsule: CapsuleShape3D = CapsuleShape3D.new()
	capsule.radius = radius
	capsule.height = height
	shape_node.shape = capsule
	shape_node.position = Vector3(0.0, 0.75, 0.0)
	add_child(shape_node)
	return shape_node


func _get_event_bus() -> Node:
	if is_inside_tree():
		return get_tree().root.get_node_or_null("EventBus")
	var main_loop: MainLoop = Engine.get_main_loop()
	if main_loop is SceneTree:
		return (main_loop as SceneTree).root.get_node_or_null("EventBus")
	return null


func receive_hit(
	packet: CombatTypes.DamagePacket,
	attacker_stats: Dictionary = {},
	attacker_node: Node3D = null
) -> CombatTypes.DamageResult:
	var actor: Node3D = get_owner_actor()
	if actor == null or packet == null:
		return CombatTypes.DamageResult.new()

	var resolved_packet: CombatTypes.DamagePacket = packet
	if resolved_packet.hit_position == Vector3.ZERO:
		var actor_pos: Vector3 = actor.global_position if actor.is_inside_tree() else actor.position
		resolved_packet.hit_position = actor_pos + Vector3(0.0, 0.85, 0.0)

	var defender_stats: Dictionary = CombatResolver.get_actor_stats(actor)
	var defender_flags: Dictionary = CombatResolver.get_defender_flags(actor)
	var result: CombatTypes.DamageResult = CombatResolver.resolve_hit(
		resolved_packet,
		attacker_stats,
		defender_stats,
		defender_flags
	)

	if result.was_friendly_blocked:
		return result

	var target_id: int = CombatResolver.get_actor_id(actor)
	var event_bus: Node = _get_event_bus()

	if result.was_parried:
		if attacker_node != null and is_instance_valid(attacker_node) and attacker_node.has_method("apply_stagger"):
			attacker_node.call("apply_stagger", 1.1)
		if event_bus != null:
			event_bus.emit_signal("sfx_requested", "parry", result.hit_position)
			event_bus.emit_signal("camera_shake_requested", 0.18, 0.16)
			event_bus.emit_signal("damage_dealt", target_id, resolved_packet, result)
		if is_inside_tree() and get_parent() != null:
			CombatVFX.spawn_parry_spark(get_tree().current_scene if get_tree().current_scene != null else get_parent(), result.hit_position)
		hit_received.emit(result, resolved_packet)
		return result

	if result.was_evaded:
		if event_bus != null:
			event_bus.emit_signal("damage_dealt", target_id, resolved_packet, result)
		hit_received.emit(result, resolved_packet)
		return result

	if result.final_amount <= 0.0:
		hit_received.emit(result, resolved_packet)
		return result

	# Apply direct damage or healing
	if result.is_healing:
		if actor.has_method("apply_heal"):
			actor.call("apply_heal", result.final_amount, resolved_packet.attacker_id)
		if event_bus != null:
			event_bus.emit_signal("healing_applied", target_id, result.final_amount, resolved_packet.attacker_id, result.hit_position)
	else:
		if actor.has_method("apply_damage_result"):
			actor.call("apply_damage_result", result, resolved_packet)
		if actor.has_method("is_downed"):
			result.target_downed = bool(actor.call("is_downed"))

		var kb: Vector3 = CombatResolver.compute_knockback(resolved_packet, result)
		if kb != Vector3.ZERO and actor.has_method("apply_knockback"):
			actor.call("apply_knockback", kb)

		if event_bus != null:
			event_bus.emit_signal("damage_dealt", target_id, resolved_packet, result)
			event_bus.emit_signal("sfx_requested", "crit" if result.was_crit else "hit", result.hit_position)
			if result.was_crit:
				event_bus.emit_signal("camera_shake_requested", 0.16, 0.14)

	# Apply Status Effects if hit succeeded
	if CombatResolver.can_apply_status(result) and not resolved_packet.status_effects.is_empty():
		var status_comp: StatusComponent = _find_status_component(actor)
		if status_comp != null:
			for st: CombatTypes.StatusInstance in resolved_packet.status_effects:
				status_comp.apply_status(st)

	hit_received.emit(result, resolved_packet)
	return result


func _find_status_component(actor: Node) -> StatusComponent:
	for child: Node in actor.get_children():
		if child is StatusComponent:
			return child as StatusComponent
	return null
