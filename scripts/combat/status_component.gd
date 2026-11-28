class_name StatusComponent
extends Node
## Manages active Status Effects (Poison, Slow, Confusion, Healing over Time)
## attached to any actor implementing the standard Actor Contract.

signal status_applied(instance: CombatTypes.StatusInstance)
signal status_expired(effect_type: Terms.StatusEffectType)

const TICK_INTERVAL: float = 1.0
const SLOW_SPEED_MULTIPLIER: float = 0.55


class ActiveStatusEntry extends RefCounted:
	var instance: CombatTypes.StatusInstance
	var tick_timer: float = 0.0

	func _init(p_instance: CombatTypes.StatusInstance) -> void:
		instance = p_instance


@export var owner_actor_path: NodePath = NodePath("..")
var owner_actor: Node3D = null
var _entries: Array[ActiveStatusEntry] = []


func _ready() -> void:
	_resolve_owner()


func _resolve_owner() -> Node3D:
	if owner_actor != null and is_instance_valid(owner_actor):
		return owner_actor
	var parent_node: Node = get_parent()
	if parent_node is Node3D:
		owner_actor = parent_node as Node3D
	elif not owner_actor_path.is_empty():
		var target: Node = get_node_or_null(owner_actor_path)
		if target is Node3D:
			owner_actor = target as Node3D
	return owner_actor


func set_owner_actor(actor: Node3D) -> void:
	owner_actor = actor


func apply_status(instance: CombatTypes.StatusInstance) -> void:
	if instance == null:
		return
	var actor: Node3D = _resolve_owner()
	if actor != null and actor.has_method("is_downed") and bool(actor.call("is_downed")):
		return

	# Refresh matching status type rather than stacking unboundedly.
	for entry: ActiveStatusEntry in _entries:
		if entry.instance.effect_type == instance.effect_type:
			entry.instance.duration = maxf(entry.instance.duration, instance.duration)
			entry.instance.remaining = maxf(entry.instance.remaining, instance.remaining)
			entry.instance.magnitude = maxf(entry.instance.magnitude, instance.magnitude)
			if instance.source_player_id >= 0:
				entry.instance.source_player_id = instance.source_player_id
			_sync_actor_modifiers()
			status_applied.emit(entry.instance)
			return

	var copy_inst: CombatTypes.StatusInstance = CombatTypes.StatusInstance.new(
		instance.effect_type,
		instance.duration,
		instance.magnitude,
		instance.source_player_id
	)
	copy_inst.remaining = instance.remaining
	_entries.append(ActiveStatusEntry.new(copy_inst))
	_sync_actor_modifiers()
	status_applied.emit(copy_inst)


func has_status(effect_type: Terms.StatusEffectType) -> bool:
	for entry: ActiveStatusEntry in _entries:
		if entry.instance.effect_type == effect_type and entry.instance.remaining > 0.0:
			return true
	return false


func get_remaining(effect_type: Terms.StatusEffectType) -> float:
	for entry: ActiveStatusEntry in _entries:
		if entry.instance.effect_type == effect_type and entry.instance.remaining > 0.0:
			return entry.instance.remaining
	return 0.0


func remove_status(effect_type: Terms.StatusEffectType) -> void:
	var removed: bool = false
	for i: int in range(_entries.size() - 1, -1, -1):
		if _entries[i].instance.effect_type == effect_type:
			_entries.remove_at(i)
			removed = true
	if removed:
		_sync_actor_modifiers()
		status_expired.emit(effect_type)


func is_slowed() -> bool:
	return has_status(Terms.StatusEffectType.SLOW)


func is_confused() -> bool:
	return has_status(Terms.StatusEffectType.CONFUSION)


func get_active_statuses() -> Array[CombatTypes.StatusInstance]:
	var list: Array[CombatTypes.StatusInstance] = []
	for entry: ActiveStatusEntry in _entries:
		list.append(entry.instance)
	return list


func clear_all() -> void:
	_entries.clear()
	_sync_actor_modifiers()


func _physics_process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	if _entries.is_empty():
		return
	var actor: Node3D = _resolve_owner()
	if actor != null and actor.has_method("is_downed") and bool(actor.call("is_downed")):
		clear_all()
		return

	var expired_types: Array[Terms.StatusEffectType] = []
	var i: int = _entries.size() - 1
	while i >= 0:
		var entry: ActiveStatusEntry = _entries[i]
		var inst: CombatTypes.StatusInstance = entry.instance

		if inst.effect_type == Terms.StatusEffectType.POISON or inst.effect_type == Terms.StatusEffectType.HEALING_OVER_TIME:
			entry.tick_timer += delta
			while entry.tick_timer >= TICK_INTERVAL and inst.remaining > 0.0:
				entry.tick_timer -= TICK_INTERVAL
				_emit_periodic_tick(actor, inst)

		inst.remaining -= delta
		if inst.remaining <= 0.0:
			expired_types.append(inst.effect_type)
			_entries.remove_at(i)
		i -= 1

	if not expired_types.is_empty():
		_sync_actor_modifiers()
		for eff_type: Terms.StatusEffectType in expired_types:
			status_expired.emit(eff_type)


func _get_event_bus() -> Node:
	if is_inside_tree():
		return get_tree().root.get_node_or_null("EventBus")
	var main_loop: MainLoop = Engine.get_main_loop()
	if main_loop is SceneTree:
		return (main_loop as SceneTree).root.get_node_or_null("EventBus")
	return null


func _emit_periodic_tick(actor: Node3D, inst: CombatTypes.StatusInstance) -> void:
	if actor == null:
		return
	var actor_id: int = CombatResolver.get_actor_id(actor)
	var world_pos: Vector3 = actor.global_position if actor.is_inside_tree() else actor.position
	var event_bus: Node = _get_event_bus()

	if inst.effect_type == Terms.StatusEffectType.POISON:
		var pkt: CombatTypes.DamagePacket = CombatTypes.DamagePacket.new()
		pkt.attacker_id = inst.source_player_id
		pkt.attacker_team = Terms.Team.NEUTRAL
		pkt.combat_category = Terms.CombatCategory.MAGIC
		pkt.damage_type = Terms.DamageType.PHYSICAL
		pkt.base_amount = inst.magnitude
		pkt.allow_friendly_fire = true
		pkt.source_ability_id = "status_poison"
		pkt.hit_position = world_pos + Vector3(0.0, 0.9, 0.0)

		var res: CombatTypes.DamageResult = CombatTypes.DamageResult.new()
		res.final_amount = inst.magnitude
		res.damage_type = Terms.DamageType.PHYSICAL
		res.hit_position = pkt.hit_position

		if actor.has_method("apply_damage_result"):
			actor.call("apply_damage_result", res, pkt)
		if actor.has_method("is_downed"):
			res.target_downed = bool(actor.call("is_downed"))
		if event_bus != null:
			event_bus.emit_signal("damage_dealt", actor_id, pkt, res)
	elif inst.effect_type == Terms.StatusEffectType.HEALING_OVER_TIME:
		if actor.has_method("apply_heal"):
			actor.call("apply_heal", inst.magnitude, inst.source_player_id)
		if event_bus != null:
			event_bus.emit_signal("healing_applied", actor_id, inst.magnitude, inst.source_player_id, world_pos + Vector3(0.0, 0.9, 0.0))


func _sync_actor_modifiers() -> void:
	var actor: Node3D = _resolve_owner()
	if actor == null:
		return
	var slowed: bool = false
	var slow_mag: float = 0.0
	var confused: bool = false
	for entry: ActiveStatusEntry in _entries:
		if entry.instance.remaining <= 0.0:
			continue
		if entry.instance.effect_type == Terms.StatusEffectType.SLOW:
			slowed = true
			slow_mag = maxf(slow_mag, entry.instance.magnitude)
		elif entry.instance.effect_type == Terms.StatusEffectType.CONFUSION:
			confused = true

	var target_speed_mult: float = 1.0
	if slowed:
		target_speed_mult = clampf(1.0 - slow_mag, 0.25, 0.90) if slow_mag > 0.0 else SLOW_SPEED_MULTIPLIER

	if actor.has_method("set_speed_multiplier"):
		actor.call("set_speed_multiplier", target_speed_mult)
	if actor.has_method("set_confused"):
		actor.call("set_confused", confused)
