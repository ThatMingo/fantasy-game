class_name ElementalInteractions
extends Node
## Tracks brief elemental primes (4.0s window) across the 6 elemental Damage Types
## (Fire, Water, Ice, Earth, Wind, Lightning) and resolves meaningful, optional
## Elemental Reactions matching CombatTypes.ElementalReactionDef.
## Poison remains strictly a Status Effect, never a Damage Type.

signal reaction_triggered(
	reaction: CombatTypes.ElementalReactionDef,
	target_actor: Node3D,
	world_position: Vector3,
	source_player_id: int
)

const PRIME_DURATION_SEC: float = 4.0

const ELEMENTAL_DAMAGE_TYPES: Array[int] = [
	int(Terms.DamageType.FIRE),
	int(Terms.DamageType.WATER),
	int(Terms.DamageType.ICE),
	int(Terms.DamageType.EARTH),
	int(Terms.DamageType.WIND),
	int(Terms.DamageType.LIGHTNING),
]

# target_id (int) -> { "element": Terms.DamageType, "expires_at": float, "source_player_id": int }
static var _primes: Dictionary = {}
static var _test_clock_offset_sec: float = 0.0
static var _active_instances: Array[ElementalInteractions] = []


func _ready() -> void:
	if not (self in _active_instances):
		_active_instances.append(self)


func _exit_tree() -> void:
	_active_instances.erase(self)


static func is_elemental_damage_type(damage_type: Terms.DamageType) -> bool:
	return int(damage_type) in ELEMENTAL_DAMAGE_TYPES


static func clear_all() -> void:
	_primes.clear()
	_test_clock_offset_sec = 0.0


static func advance_clock_for_test(seconds: float) -> void:
	_test_clock_offset_sec += seconds
	_prune_expired()


static func _now_seconds() -> float:
	return float(Time.get_ticks_msec()) * 0.001 + _test_clock_offset_sec


static func _prune_expired() -> void:
	var now: float = _now_seconds()
	var expired_ids: Array = []
	for key: Variant in _primes.keys():
		var entry: Dictionary = _primes[key] as Dictionary
		if now > float(entry.get("expires_at", 0.0)):
			expired_ids.append(key)
	for key: Variant in expired_ids:
		_primes.erase(key)


static func get_active_prime(target_id: int) -> int:
	_prune_expired()
	if not _primes.has(target_id):
		return -1
	var entry: Dictionary = _primes[target_id] as Dictionary
	return int(entry.get("element", -1))


static func get_actor_prime(target_actor: Node3D) -> int:
	if target_actor == null or not is_instance_valid(target_actor):
		return -1
	return get_active_prime(CombatResolver.get_actor_id(target_actor))


static func clear_prime(target_id: int) -> void:
	_primes.erase(target_id)


static func on_damage_received(
	target_actor: Node3D,
	packet: CombatTypes.DamagePacket,
	result: CombatTypes.DamageResult
) -> CombatTypes.ElementalReactionDef:
	if target_actor == null or packet == null or result == null:
		return null
	if result.is_healing or result.was_friendly_blocked or result.was_evaded or result.was_parried:
		return null
	if result.final_amount <= 0.0:
		return null
	if packet.source_ability_id.begins_with("reaction_") or packet.source_ability_id.begins_with("status_"):
		return null
	if not is_elemental_damage_type(packet.damage_type):
		return null

	return apply_elemental_hit(
		target_actor,
		packet.damage_type,
		packet.attacker_id,
		packet.hit_position if packet.hit_position != Vector3.ZERO else Vector3.INF,
		packet.attacker_team,
		packet.allow_friendly_fire
	)


static func apply_elemental_hit(
	target_actor: Node3D,
	damage_type: Terms.DamageType,
	source_player_id: int = -1,
	hit_position: Vector3 = Vector3.INF,
	attacker_team: Terms.Team = Terms.Team.PLAYERS,
	allow_friendly_fire: bool = false,
	vfx_parent: Node = null
) -> CombatTypes.ElementalReactionDef:
	if target_actor == null or not is_instance_valid(target_actor):
		return null
	if not is_elemental_damage_type(damage_type):
		return null
	if target_actor.has_method("is_downed") and bool(target_actor.call("is_downed")):
		return null

	_prune_expired()
	var target_id: int = CombatResolver.get_actor_id(target_actor)
	var now: float = _now_seconds()

	if not _primes.has(target_id):
		_primes[target_id] = {
			"element": int(damage_type),
			"expires_at": now + PRIME_DURATION_SEC,
			"source_player_id": source_player_id,
		}
		return null

	var existing: Dictionary = _primes[target_id] as Dictionary
	var primed_elem: Terms.DamageType = int(existing.get("element", int(damage_type))) as Terms.DamageType
	if primed_elem == damage_type:
		existing["expires_at"] = now + PRIME_DURATION_SEC
		existing["source_player_id"] = source_player_id
		_primes[target_id] = existing
		return null

	var reaction: CombatTypes.ElementalReactionDef = CombatTypes.find_elemental_reaction(primed_elem, damage_type)
	if reaction == null:
		# Replace prime with the newer element when no reaction pair is defined.
		_primes[target_id] = {
			"element": int(damage_type),
			"expires_at": now + PRIME_DURATION_SEC,
			"source_player_id": source_player_id,
		}
		return null

	# Consume prime and execute reaction.
	_primes.erase(target_id)
	var resolved_pos: Vector3 = hit_position
	if resolved_pos == Vector3.INF:
		resolved_pos = target_actor.global_position if target_actor.is_inside_tree() else target_actor.position
	if resolved_pos.y < 0.2:
		resolved_pos.y += 0.6

	_execute_reaction(
		reaction,
		target_actor,
		resolved_pos,
		source_player_id,
		attacker_team,
		allow_friendly_fire,
		vfx_parent
	)
	return reaction


func process_hit(
	target_actor: Node3D,
	damage_type: Terms.DamageType,
	source_player_id: int = -1,
	hit_position: Vector3 = Vector3.INF,
	attacker_team: Terms.Team = Terms.Team.PLAYERS,
	allow_friendly_fire: bool = false
) -> CombatTypes.ElementalReactionDef:
	return ElementalInteractions.apply_elemental_hit(
		target_actor,
		damage_type,
		source_player_id,
		hit_position,
		attacker_team,
		allow_friendly_fire,
		get_parent()
	)


static func _execute_reaction(
	reaction: CombatTypes.ElementalReactionDef,
	primary_target: Node3D,
	world_pos: Vector3,
	source_player_id: int,
	attacker_team: Terms.Team,
	allow_friendly_fire: bool,
	vfx_parent: Node
) -> void:
	var event_bus: Node = _get_event_bus(primary_target)
	var resolved_vfx_parent: Node = vfx_parent if vfx_parent != null else _get_vfx_parent(primary_target)
	var target_team: Terms.Team = CombatResolver.get_actor_team(primary_target)

	# 1. Apply primary burst damage & status to the struck target
	_apply_reaction_damage_to_actor(
		primary_target,
		reaction,
		reaction.bonus_damage,
		world_pos,
		source_player_id,
		attacker_team,
		allow_friendly_fire,
		event_bus
	)
	_apply_reaction_statuses(primary_target, reaction, source_player_id)

	# 2. Secondary reaction effects (AoE spread / chain lightning)
	var secondary_actors: Array[Node3D] = _find_nearby_actors(
		primary_target,
		world_pos,
		reaction.radius,
		target_team,
		attacker_team,
		allow_friendly_fire
	)

	match reaction.id:
		"electro_surge":
			# Chain lightning arcs up to 3 nearby foes
			var max_chains: int = mini(3, secondary_actors.size())
			for i: int in range(max_chains):
				var chain_target: Node3D = secondary_actors[i]
				var t_pos: Vector3 = chain_target.global_position if chain_target.is_inside_tree() else chain_target.position
				_apply_reaction_damage_to_actor(
					chain_target,
					reaction,
					reaction.bonus_damage * 0.65,
					t_pos,
					source_player_id,
					attacker_team,
					allow_friendly_fire,
					event_bus
				)
				if resolved_vfx_parent != null:
					CombatVFX.spawn_lightning_arc(resolved_vfx_parent, world_pos, t_pos, reaction.accent_color)
		"flare_surge":
			# Wide AoE fire spread to all nearby foes
			for nearby: Node3D in secondary_actors:
				var n_pos: Vector3 = nearby.global_position if nearby.is_inside_tree() else nearby.position
				_apply_reaction_damage_to_actor(
					nearby,
					reaction,
					reaction.bonus_damage * 0.75,
					n_pos,
					source_player_id,
					attacker_team,
					allow_friendly_fire,
					event_bus
				)
		"steam_cloud", "shatter_freeze", "molten_crust", "brittle_shatter":
			for nearby: Node3D in secondary_actors:
				var n_pos: Vector3 = nearby.global_position if nearby.is_inside_tree() else nearby.position
				_apply_reaction_damage_to_actor(
					nearby,
					reaction,
					reaction.bonus_damage * 0.50,
					n_pos,
					source_player_id,
					attacker_team,
					allow_friendly_fire,
					event_bus
				)
				_apply_reaction_statuses(nearby, reaction, source_player_id)

	if resolved_vfx_parent != null:
		CombatVFX.spawn_elemental_reaction(resolved_vfx_parent, world_pos, reaction)

	if event_bus != null:
		event_bus.emit_signal("elemental_reaction_triggered", reaction, world_pos, source_player_id)
		event_bus.emit_signal("sfx_requested", "synergy", world_pos)

	for inst: ElementalInteractions in _active_instances:
		if is_instance_valid(inst):
			inst.reaction_triggered.emit(reaction, primary_target, world_pos, source_player_id)


static func _apply_reaction_damage_to_actor(
	actor: Node3D,
	reaction: CombatTypes.ElementalReactionDef,
	amount: float,
	hit_pos: Vector3,
	source_player_id: int,
	attacker_team: Terms.Team,
	allow_friendly_fire: bool,
	event_bus: Node
) -> void:
	if actor == null or not is_instance_valid(actor) or amount <= 0.0:
		return
	if actor.has_method("is_downed") and bool(actor.call("is_downed")):
		return

	var pkt: CombatTypes.DamagePacket = CombatTypes.DamagePacket.new()
	pkt.attacker_id = source_player_id
	pkt.attacker_team = attacker_team
	pkt.combat_category = Terms.CombatCategory.MAGIC
	pkt.damage_type = reaction.damage_type
	pkt.base_amount = amount
	pkt.crit_chance = 0.0
	pkt.allow_friendly_fire = allow_friendly_fire
	pkt.source_ability_id = "reaction_" + reaction.id
	pkt.hit_position = hit_pos

	var def_stats: Dictionary = CombatResolver.get_actor_stats(actor)
	var def_flags: Dictionary = CombatResolver.get_defender_flags(actor)
	var res: CombatTypes.DamageResult = CombatResolver.resolve_hit(pkt, {}, def_stats, def_flags, 0.99, 0.99)
	if res.was_friendly_blocked or res.was_evaded or res.was_parried or res.final_amount <= 0.0:
		return

	if actor.has_method("apply_damage_result"):
		actor.call("apply_damage_result", res, pkt)
	if actor.has_method("is_downed"):
		res.target_downed = bool(actor.call("is_downed"))
	if event_bus != null:
		event_bus.emit_signal("damage_dealt", CombatResolver.get_actor_id(actor), pkt, res)


static func _apply_reaction_statuses(
	actor: Node3D,
	reaction: CombatTypes.ElementalReactionDef,
	source_player_id: int
) -> void:
	if actor == null or not is_instance_valid(actor):
		return
	var sc: StatusComponent = _find_status_component(actor)
	if sc == null:
		return
	if reaction.applies_status:
		sc.apply_status(
			CombatTypes.StatusInstance.new(
				reaction.status_type,
				reaction.status_duration,
				reaction.status_magnitude,
				source_player_id
			)
		)
	# Steam Cloud also applies a brief Slow alongside disorienting steam
	if reaction.id == "steam_cloud":
		sc.apply_status(
			CombatTypes.StatusInstance.new(
				Terms.StatusEffectType.SLOW,
				2.5,
				0.35,
				source_player_id
			)
		)


static func _find_nearby_actors(
	primary_target: Node3D,
	center: Vector3,
	radius: float,
	target_team: Terms.Team,
	attacker_team: Terms.Team,
	allow_friendly_fire: bool
) -> Array[Node3D]:
	var list: Array[Node3D] = []
	var tree: SceneTree = _get_scene_tree(primary_target)
	if tree == null:
		return list

	var seen_ids: Array[int] = [CombatResolver.get_actor_id(primary_target)]
	var candidate_nodes: Array[Node] = []
	candidate_nodes.append_array(tree.get_nodes_in_group("combat_hurtbox"))
	candidate_nodes.append_array(tree.get_nodes_in_group("enemies"))
	candidate_nodes.append_array(tree.get_nodes_in_group("players"))

	for node: Node in candidate_nodes:
		var actor: Node3D = null
		if node is Hurtbox:
			actor = (node as Hurtbox).get_owner_actor()
		elif node is Node3D:
			actor = node as Node3D
		if actor == null or not is_instance_valid(actor) or actor.is_queued_for_deletion():
			continue
		if actor == primary_target:
			continue
		if actor.has_method("is_downed") and bool(actor.call("is_downed")):
			continue
		var actor_team: Terms.Team = CombatResolver.get_actor_team(actor)
		if actor_team != target_team:
			continue
		if actor_team == attacker_team and not allow_friendly_fire:
			continue
		var aid: int = CombatResolver.get_actor_id(actor)
		if aid in seen_ids:
			continue
		var actor_pos: Vector3 = actor.global_position if actor.is_inside_tree() else actor.position
		if Vector2(actor_pos.x - center.x, actor_pos.z - center.z).length() <= radius:
			seen_ids.append(aid)
			list.append(actor)

	list.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		var pa: Vector3 = a.global_position if a.is_inside_tree() else a.position
		var pb: Vector3 = b.global_position if b.is_inside_tree() else b.position
		return pa.distance_squared_to(center) < pb.distance_squared_to(center)
	)
	return list


static func _find_status_component(actor: Node) -> StatusComponent:
	for child: Node in actor.get_children():
		if child is StatusComponent:
			return child as StatusComponent
	return null


static func _get_scene_tree(anchor: Node) -> SceneTree:
	if anchor != null and anchor.is_inside_tree():
		return anchor.get_tree()
	var main_loop: MainLoop = Engine.get_main_loop()
	if main_loop is SceneTree:
		return main_loop as SceneTree
	return null


static func _get_event_bus(anchor: Node) -> Node:
	var tree: SceneTree = _get_scene_tree(anchor)
	if tree != null:
		return tree.root.get_node_or_null("EventBus")
	return null


static func _get_vfx_parent(anchor: Node) -> Node:
	var tree: SceneTree = _get_scene_tree(anchor)
	if tree != null:
		if tree.current_scene != null:
			return tree.current_scene
		return tree.root
	if anchor != null:
		return anchor.get_parent()
	return null
