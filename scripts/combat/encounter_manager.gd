class_name EncounterManager
extends Node
## Manages combat encounters: regular packs, elite enemies, mid-battle
## reinforcement waves (spawning, not respawning), environmental hazards
## (bramble thorn patches & reactive arcane crystals), large encounters,
## boss encounters (story-specific vs repeatable), and Zone leave/return respawning.

signal encounter_spawned(encounter_id: String, enemies: Array)
signal reinforcement_wave_spawned(wave_id: String, enemies: Array)
signal environmental_hazard_spawned(hazard_id: String, hazard_node: Node3D)
signal zone_respawned(zone_id: Terms.ZoneId, respawned_enemies: Array)


class EnvironmentalHazard extends Node3D:
	signal hazard_triggered(hazard_id: String, target_actor: Node3D, damage: float)
	signal hazard_reacted(hazard_id: String, reaction: CombatTypes.ElementalReactionDef)

	var hazard_id: String = ""
	var hazard_type: String = "bramble_patch" # "bramble_patch" or "arcane_crystal"
	var zone_id: Terms.ZoneId = Terms.ZoneId.SUNLIT_MEADOW
	var radius: float = 2.6
	var tick_interval: float = 1.1
	var tick_damage: float = 8.0
	var actor_id: int = 9000
	var team: Terms.Team = Terms.Team.NEUTRAL

	var _tick_timer: float = 0.0
	var _consumed: bool = false
	var _hurtbox: Hurtbox = null
	var _status_comp: StatusComponent = null
	var _visual_root: Node3D = null

	func configure(
		p_id: String,
		p_type: String,
		p_radius: float = 2.6,
		p_zone_id: Terms.ZoneId = Terms.ZoneId.SUNLIT_MEADOW
	) -> void:
		hazard_id = p_id
		hazard_type = p_type
		radius = maxf(1.0, p_radius)
		zone_id = p_zone_id
		actor_id = int(abs(get_instance_id()) % 100000) + 9000
		team = Terms.Team.NEUTRAL
		if hazard_type == "arcane_crystal":
			tick_damage = 10.0
			tick_interval = 1.6
		else:
			tick_damage = 8.0
			tick_interval = 1.0
		_build_hazard_visual()
		_ensure_combat_nodes()

	func _build_hazard_visual() -> void:
		if _visual_root != null:
			_visual_root.queue_free()
		_visual_root = Node3D.new()
		_visual_root.name = "HazardVisual"
		add_child(_visual_root)

		if hazard_type == "arcane_crystal":
			var crystal_mat: StandardMaterial3D = MeshFactory.make_emissive_material(
				Terms.damage_type_color(Terms.DamageType.LIGHTNING),
				1.6,
				0.25
			)
			var base_mat: StandardMaterial3D = MeshFactory.make_stone_material(Color(0.36, 0.38, 0.44))
			var plinth: MeshInstance3D = MeshFactory.make_mesh_instance(
				MeshFactory.create_cylinder(0.55, 0.72, 0.28, 7),
				base_mat,
				"CrystalPlinth"
			)
			plinth.position = Vector3(0.0, 0.14, 0.0)
			_visual_root.add_child(plinth)

			var spire: MeshInstance3D = MeshFactory.make_mesh_instance(
				MeshFactory.create_cone(0.36, 1.35, 5),
				crystal_mat,
				"ArcaneCrystalSpire"
			)
			spire.position = Vector3(0.0, 0.85, 0.0)
			_visual_root.add_child(spire)
		else:
			var thorn_mat: StandardMaterial3D = MeshFactory.make_matte_material(Color(0.30, 0.20, 0.24), 0.88)
			var leaf_mat: StandardMaterial3D = MeshFactory.make_foliage_material(Color(0.24, 0.44, 0.22))
			var patch_disc: MeshInstance3D = MeshFactory.make_mesh_instance(
				MeshFactory.create_cylinder(radius * 0.92, radius, 0.06, 12),
				leaf_mat,
				"BramblePatchDisc",
				GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			)
			patch_disc.position = Vector3(0.0, 0.03, 0.0)
			_visual_root.add_child(patch_disc)

			for i: int in range(6):
				var angle: float = float(i) * (TAU / 6.0)
				var spike: MeshInstance3D = MeshFactory.make_mesh_instance(
					MeshFactory.create_cone(0.14, 0.48, 5),
					thorn_mat,
					"BrambleThorn_" + str(i)
				)
				spike.position = Vector3(cos(angle) * radius * 0.55, 0.24, sin(angle) * radius * 0.55)
				spike.rotation.z = 0.22
				_visual_root.add_child(spike)

	func _ensure_combat_nodes() -> void:
		if _hurtbox == null:
			_hurtbox = Hurtbox.new()
			_hurtbox.name = "HazardHurtbox"
			add_child(_hurtbox)
			_hurtbox.set_owner_actor(self)
			_hurtbox.configure_shape(0.65, 1.4, Vector3(0.0, 0.7, 0.0))
		if _status_comp == null:
			_status_comp = StatusComponent.new()
			_status_comp.name = "StatusComponent"
			add_child(_status_comp)
			_status_comp.set_owner_actor(self)

	func _physics_process(delta: float) -> void:
		step(delta)

	func step(delta: float) -> void:
		if _consumed or WorldState.is_paused or delta <= 0.0:
			return
		_tick_timer += delta
		if _tick_timer >= tick_interval:
			_tick_timer -= tick_interval
			trigger_pulse()

	func trigger_pulse() -> Array[Node3D]:
		var affected: Array[Node3D] = []
		if _consumed or not is_inside_tree():
			return affected

		var tree: SceneTree = get_tree()
		var targets: Array[Node3D] = []
		for node: Node in tree.get_nodes_in_group("players"):
			if node is Node3D and is_instance_valid(node):
				targets.append(node as Node3D)
		if hazard_type == "bramble_patch":
			for node: Node in tree.get_nodes_in_group("enemies"):
				if node is Node3D and is_instance_valid(node):
					targets.append(node as Node3D)

		var pos: Vector3 = global_position
		for actor: Node3D in targets:
			if actor.has_method("is_downed") and bool(actor.call("is_downed")):
				continue
			var a_pos: Vector3 = actor.global_position
			if Vector2(a_pos.x - pos.x, a_pos.z - pos.z).length() > radius:
				continue
			_apply_hazard_hit(actor, pos)
			affected.append(actor)

		var pulse_color: Color = (
			Terms.damage_type_color(Terms.DamageType.LIGHTNING)
			if hazard_type == "arcane_crystal"
			else Color(0.56, 0.84, 0.34)
		)
		var vfx_p: Node = tree.current_scene if tree.current_scene != null else get_parent()
		if vfx_p != null:
			CombatVFX.spawn_hazard_pulse(vfx_p, pos, pulse_color, radius)
		return affected

	func _apply_hazard_hit(actor: Node3D, origin: Vector3) -> void:
		var pkt: CombatTypes.DamagePacket = CombatTypes.DamagePacket.new()
		pkt.attacker_id = actor_id
		pkt.attacker_team = Terms.Team.NEUTRAL
		pkt.combat_category = Terms.CombatCategory.MAGIC if hazard_type == "arcane_crystal" else Terms.CombatCategory.MELEE
		pkt.damage_type = Terms.DamageType.LIGHTNING if hazard_type == "arcane_crystal" else Terms.DamageType.EARTH
		pkt.base_amount = tick_damage
		pkt.crit_chance = 0.0
		pkt.allow_friendly_fire = true
		pkt.source_ability_id = "hazard_" + hazard_type
		pkt.hit_position = actor.global_position + Vector3(0.0, 0.7, 0.0)
		var push: Vector3 = actor.global_position - origin
		push.y = 0.0
		if push.length_squared() > 0.001:
			pkt.knockback = push.normalized() * 3.0

		if hazard_type == "bramble_patch":
			pkt.status_effects.append(
				CombatTypes.StatusInstance.new(Terms.StatusEffectType.SLOW, 1.8, 0.30, actor_id)
			)

		var hurtbox: Hurtbox = null
		for child: Node in actor.get_children():
			if child is Hurtbox:
				hurtbox = child as Hurtbox
				break

		if hurtbox != null:
			var res: CombatTypes.DamageResult = hurtbox.receive_hit(pkt, {}, self)
			hazard_triggered.emit(hazard_id, actor, res.final_amount)
		else:
			var def_stats: Dictionary = CombatResolver.get_actor_stats(actor)
			var def_flags: Dictionary = CombatResolver.get_defender_flags(actor)
			var res: CombatTypes.DamageResult = CombatResolver.resolve_hit(pkt, {}, def_stats, def_flags, 0.99, 0.99)
			if res.final_amount > 0.0 and actor.has_method("apply_damage_result"):
				actor.call("apply_damage_result", res, pkt)
			hazard_triggered.emit(hazard_id, actor, res.final_amount)

	# Actor Combat Contract so players can strike hazards (e.g. Arcane Crystal / Bramble Patch)
	func get_combat_stats() -> Dictionary:
		return { "attributes": {}, "defense": 0.0, "evasion": 0.0, "crit_chance": 0.0 }

	func is_blocking() -> bool:
		return false

	func is_parry_window() -> bool:
		return false

	func is_invulnerable() -> bool:
		return _consumed

	func is_downed() -> bool:
		return _consumed

	func apply_damage_result(result: CombatTypes.DamageResult, packet: CombatTypes.DamagePacket = null) -> void:
		if _consumed or result == null or packet == null or result.final_amount <= 0.0:
			return
		var pos: Vector3 = global_position if is_inside_tree() else position
		if hazard_type == "arcane_crystal":
			# Prime with Lightning then react with incoming element
			if ElementalInteractions.get_actor_prime(self) < 0:
				ElementalInteractions.apply_elemental_hit(self, Terms.DamageType.LIGHTNING, packet.attacker_id, pos, packet.attacker_team, true)
			var reaction: CombatTypes.ElementalReactionDef = ElementalInteractions.apply_elemental_hit(
				self,
				packet.damage_type,
				packet.attacker_id,
				pos,
				packet.attacker_team,
				packet.allow_friendly_fire
			)
			if reaction != null:
				hazard_reacted.emit(hazard_id, reaction)
				_spread_crystal_reaction_to_nearby_enemies(reaction, pos, packet.attacker_id)
		elif hazard_type == "bramble_patch" and packet.damage_type == Terms.DamageType.FIRE:
			var reaction_fire: CombatTypes.ElementalReactionDef = CombatTypes.find_elemental_reaction(Terms.DamageType.EARTH, Terms.DamageType.FIRE)
			if reaction_fire != null:
				hazard_reacted.emit(hazard_id, reaction_fire)
				_spread_crystal_reaction_to_nearby_enemies(reaction_fire, pos, packet.attacker_id)
			_consumed = true
			visible = false

	func _spread_crystal_reaction_to_nearby_enemies(
		reaction: CombatTypes.ElementalReactionDef,
		origin: Vector3,
		source_player_id: int
	) -> void:
		if not is_inside_tree():
			return
		for node: Node in get_tree().get_nodes_in_group("enemies"):
			if not (node is Node3D) or not is_instance_valid(node):
				continue
			var enemy: Node3D = node as Node3D
			if enemy.has_method("is_downed") and bool(enemy.call("is_downed")):
				continue
			if Vector2(enemy.global_position.x - origin.x, enemy.global_position.z - origin.z).length() <= reaction.radius + 1.5:
				var pkt: CombatTypes.DamagePacket = CombatTypes.DamagePacket.new()
				pkt.attacker_id = source_player_id
				pkt.attacker_team = Terms.Team.PLAYERS
				pkt.combat_category = Terms.CombatCategory.MAGIC
				pkt.damage_type = reaction.damage_type
				pkt.base_amount = reaction.bonus_damage
				pkt.source_ability_id = "reaction_" + reaction.id
				pkt.hit_position = enemy.global_position + Vector3(0.0, 0.7, 0.0)
				var res: CombatTypes.DamageResult = CombatResolver.resolve_hit(pkt, {}, CombatResolver.get_actor_stats(enemy), CombatResolver.get_defender_flags(enemy), 0.99, 0.99)
				if res.final_amount > 0.0 and enemy.has_method("apply_damage_result"):
					enemy.call("apply_damage_result", res, pkt)


@export var resolve_enemy_attacks_internally: bool = true

var spawn_parent: Node3D = null

# int(zone_id) -> Array[Dictionary]
var _zone_spawn_registry: Dictionary = {}
# int(zone_id) -> Array[EnemyBase]
var _active_zone_enemies: Dictionary = {}
# Array[EnemyBase] (mid-battle spawns that do NOT respawn on zone return)
var _active_reinforcements: Array[EnemyBase] = []
var _hazards: Dictionary = {}
var _enemy_hitboxes: Dictionary = {}


func _ready() -> void:
	add_to_group("encounter_managers")


func set_spawn_parent(parent_node: Node3D) -> void:
	spawn_parent = parent_node


func _get_spawn_parent() -> Node3D:
	if spawn_parent != null and is_instance_valid(spawn_parent):
		return spawn_parent
	if get_parent() is Node3D:
		return get_parent() as Node3D
	return null


func spawn_regular_encounter(
	encounter_id: String,
	zone_id: Terms.ZoneId,
	spawn_specs: Array[Dictionary]
) -> Array[EnemyBase]:
	var spawned: Array[EnemyBase] = []
	for i: int in range(spawn_specs.size()):
		var spec: Dictionary = spawn_specs[i].duplicate(true)
		if str(spec.get("id", "")).is_empty():
			spec["id"] = "%s_%d" % [encounter_id, i]
		spec["zone_id"] = int(zone_id)
		spec["is_reinforcement"] = false
		_register_zone_spawn(zone_id, spec)
		var enemy: EnemyBase = _spawn_enemy_from_spec(spec)
		if enemy != null:
			spawned.append(enemy)
	encounter_spawned.emit(encounter_id, spawned)
	return spawned


func spawn_elite_encounter(
	encounter_id: String,
	zone_id: Terms.ZoneId,
	enemy_type: String,
	world_pos: Vector3,
	is_objective_target: bool = false
) -> EnemyBase:
	var spec: Dictionary = {
		"id": encounter_id,
		"enemy_type": enemy_type,
		"position": world_pos,
		"zone_id": int(zone_id),
		"is_elite": true,
		"is_objective_target": is_objective_target,
		"is_reinforcement": false,
	}
	_register_zone_spawn(zone_id, spec)
	var enemy: EnemyBase = _spawn_enemy_from_spec(spec)
	if enemy != null:
		encounter_spawned.emit(encounter_id, [enemy])
	return enemy


func spawn_large_encounter(
	encounter_id: String,
	zone_id: Terms.ZoneId,
	center_pos: Vector3,
	count: int = 6,
	include_elite: bool = true
) -> Array[EnemyBase]:
	var archetypes: Array[String] = ["bramble_slime", "bandit_ferret", "thorn_boar", "moss_archer", "stone_badger"]
	var specs: Array[Dictionary] = []
	var total: int = maxi(4, count)
	for i: int in range(total):
		var angle: float = float(i) * (TAU / float(total))
		var offset: Vector3 = Vector3(cos(angle) * 3.8, 0.0, sin(angle) * 3.8)
		var is_leader: bool = include_elite and (i == 0)
		var e_type: String = "stone_badger" if is_leader else archetypes[i % archetypes.size()]
		specs.append({
			"id": "%s_member_%d" % [encounter_id, i],
			"enemy_type": e_type,
			"position": center_pos + offset,
			"is_elite": is_leader,
		})
	return spawn_regular_encounter(encounter_id, zone_id, specs)


func spawn_boss_encounter(
	boss_id: String,
	enemy_type: String,
	zone_id: Terms.ZoneId,
	world_pos: Vector3,
	is_story_boss: bool = false,
	is_elite: bool = true,
	is_objective_target: bool = false
) -> EnemyBase:
	var spec: Dictionary = {
		"id": boss_id,
		"enemy_type": enemy_type,
		"position": world_pos,
		"zone_id": int(zone_id),
		"is_elite": is_elite,
		"is_boss": true,
		"is_story_boss": is_story_boss,
		"is_objective_target": is_objective_target,
		"is_reinforcement": false,
	}
	_register_zone_spawn(zone_id, spec)
	var boss: EnemyBase = _spawn_enemy_from_spec(spec)
	if boss != null:
		encounter_spawned.emit(boss_id, [boss])
	return boss


func trigger_reinforcement_wave(
	wave_id: String,
	spawn_specs: Array[Dictionary],
	zone_id: Terms.ZoneId = Terms.ZoneId.SUNLIT_MEADOW
) -> Array[EnemyBase]:
	var spawned: Array[EnemyBase] = []
	for i: int in range(spawn_specs.size()):
		var spec: Dictionary = spawn_specs[i].duplicate(true)
		if str(spec.get("id", "")).is_empty():
			spec["id"] = "%s_wave_%d" % [wave_id, i]
		spec["zone_id"] = int(zone_id)
		spec["is_reinforcement"] = true
		var enemy: EnemyBase = _spawn_enemy_from_spec(spec)
		if enemy != null:
			_active_reinforcements.append(enemy)
			spawned.append(enemy)
	reinforcement_wave_spawned.emit(wave_id, spawned)
	return spawned


func spawn_environmental_hazard(
	hazard_id: String,
	hazard_type: String,
	world_pos: Vector3,
	radius: float = 2.6,
	zone_id: Terms.ZoneId = Terms.ZoneId.SUNLIT_MEADOW
) -> EnvironmentalHazard:
	var parent_node: Node3D = _get_spawn_parent()
	if parent_node == null:
		return null
	var hazard: EnvironmentalHazard = EnvironmentalHazard.new()
	hazard.name = "Hazard_" + hazard_id
	hazard.position = world_pos
	parent_node.add_child(hazard)
	hazard.configure(hazard_id, hazard_type, radius, zone_id)
	_hazards[hazard_id] = hazard
	environmental_hazard_spawned.emit(hazard_id, hazard)
	return hazard


func respawn_zone_encounters(zone_id: Terms.ZoneId) -> Array[EnemyBase]:
	var z_key: int = int(zone_id)
	var specs: Array = _zone_spawn_registry.get(z_key, []) as Array
	var respawned: Array[EnemyBase] = []

	for spec_val: Variant in specs:
		if not (spec_val is Dictionary):
			continue
		var spec: Dictionary = spec_val as Dictionary
		var e_id: String = str(spec.get("id", ""))
		var is_story: bool = bool(spec.get("is_story_boss", false))
		if WorldState.defeated_enemy_ids.has(e_id):
			continue
		if is_story and WorldState.is_story_boss_defeated(e_id):
			continue
		if _is_enemy_currently_alive(z_key, e_id):
			continue
		var enemy: EnemyBase = _spawn_enemy_from_spec(spec)
		if enemy != null:
			respawned.append(enemy)

	zone_respawned.emit(zone_id, respawned)
	return respawned


func on_zone_left_and_reentered(zone_id: Terms.ZoneId) -> Array[EnemyBase]:
	var z_key: int = int(zone_id)
	# Clear lingering enemy nodes from previous visit to this zone
	var prev_list: Array = _active_zone_enemies.get(z_key, []) as Array
	for en_val: Variant in prev_list:
		if en_val is Node and is_instance_valid(en_val):
			(en_val as Node).queue_free()
	_active_zone_enemies[z_key] = []

	# Clear mid-battle reinforcements (they do not respawn on zone re-entry)
	for i: int in range(_active_reinforcements.size() - 1, -1, -1):
		var ref_en: EnemyBase = _active_reinforcements[i]
		if ref_en != null and is_instance_valid(ref_en) and int(ref_en.zone_id) == z_key:
			ref_en.queue_free()
			_active_reinforcements.remove_at(i)

	WorldState.on_zone_left_and_reentered(zone_id)
	return respawn_zone_encounters(zone_id)


func get_active_enemies(zone_id: Terms.ZoneId = Terms.ZoneId.SUNLIT_MEADOW) -> Array[EnemyBase]:
	var result: Array[EnemyBase] = []
	var z_key: int = int(zone_id)
	var list: Array = _active_zone_enemies.get(z_key, []) as Array
	for en_val: Variant in list:
		if en_val is EnemyBase and is_instance_valid(en_val) and not (en_val as EnemyBase).is_queued_for_deletion():
			if not (en_val as EnemyBase).is_downed():
				result.append(en_val as EnemyBase)
	for ref_en: EnemyBase in _active_reinforcements:
		if ref_en != null and is_instance_valid(ref_en) and not ref_en.is_queued_for_deletion():
			if int(ref_en.zone_id) == z_key and not ref_en.is_downed():
				result.append(ref_en)
	return result


func get_active_reinforcements() -> Array[EnemyBase]:
	var result: Array[EnemyBase] = []
	for ref_en: EnemyBase in _active_reinforcements:
		if ref_en != null and is_instance_valid(ref_en) and not ref_en.is_queued_for_deletion() and not ref_en.is_downed():
			result.append(ref_en)
	return result


func _register_zone_spawn(zone_id: Terms.ZoneId, spec: Dictionary) -> void:
	var z_key: int = int(zone_id)
	if not _zone_spawn_registry.has(z_key):
		_zone_spawn_registry[z_key] = []
	var list: Array = _zone_spawn_registry[z_key] as Array
	var e_id: String = str(spec.get("id", ""))
	for i: int in range(list.size()):
		var existing: Dictionary = list[i] as Dictionary
		if str(existing.get("id", "")) == e_id:
			list[i] = spec.duplicate(true)
			return
	list.append(spec.duplicate(true))
	if not e_id.is_empty():
		WorldState.register_enemy_zone(e_id, zone_id)


func _is_enemy_currently_alive(z_key: int, enemy_id: String) -> bool:
	var list: Array = _active_zone_enemies.get(z_key, []) as Array
	for en_val: Variant in list:
		if en_val is EnemyBase and is_instance_valid(en_val) and not (en_val as EnemyBase).is_queued_for_deletion():
			var en: EnemyBase = en_val as EnemyBase
			if en.enemy_id == enemy_id and not en.is_downed():
				return true
	return false


func _spawn_enemy_from_spec(spec: Dictionary) -> EnemyBase:
	var parent_node: Node3D = _get_spawn_parent()
	if parent_node == null:
		return null

	var e_id: String = str(spec.get("id", ""))
	var e_type: String = str(spec.get("enemy_type", "bramble_slime"))
	var z_id: Terms.ZoneId = int(spec.get("zone_id", int(Terms.ZoneId.SUNLIT_MEADOW))) as Terms.ZoneId
	var is_reinf: bool = bool(spec.get("is_reinforcement", false))
	var is_story: bool = bool(spec.get("is_story_boss", false))
	var is_boss_flag: bool = bool(spec.get("is_boss", false)) or (e_type == "briar_warden")
	var is_elite_flag: bool = bool(spec.get("is_elite", false))
	var is_obj: bool = bool(spec.get("is_objective_target", false))

	if not is_reinf:
		if WorldState.defeated_enemy_ids.has(e_id):
			return null
		if is_story and WorldState.is_story_boss_defeated(e_id):
			return null

	var enemy: EnemyBase = EnemyBase.new()
	enemy.name = "Enemy_" + (e_id if not e_id.is_empty() else e_type)
	enemy.enemy_type = e_type
	enemy.enemy_id = e_id
	enemy.zone_id = z_id
	enemy.is_reinforcement = is_reinf
	enemy.is_story_boss = is_story
	enemy.is_boss = is_boss_flag
	enemy.is_elite = is_elite_flag
	enemy.is_objective_target = is_obj
	enemy.position = spec.get("position", Vector3.ZERO) as Vector3
	parent_node.add_child(enemy)
	enemy.configure(e_type, e_id, is_obj, is_elite_flag)

	if not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
		return null

	_attach_combat_components(enemy)

	if not enemy.reinforcement_wave_requested.is_connected(_on_boss_reinforcement_requested):
		enemy.reinforcement_wave_requested.connect(_on_boss_reinforcement_requested)
	if not enemy.enemy_defeated.is_connected(_on_managed_enemy_defeated):
		enemy.enemy_defeated.connect(_on_managed_enemy_defeated)
	if resolve_enemy_attacks_internally and not enemy.enemy_attack_triggered.is_connected(_on_managed_enemy_attack):
		enemy.enemy_attack_triggered.connect(_on_managed_enemy_attack)

	if not is_reinf:
		var z_key: int = int(z_id)
		if not _active_zone_enemies.has(z_key):
			_active_zone_enemies[z_key] = []
		(_active_zone_enemies[z_key] as Array).append(enemy)

	return enemy


func _attach_combat_components(enemy: EnemyBase) -> void:
	if enemy.get_node_or_null("Hurtbox") == null:
		var hurtbox: Hurtbox = Hurtbox.new()
		hurtbox.name = "Hurtbox"
		enemy.add_child(hurtbox)
		hurtbox.set_owner_actor(enemy)
		var h_radius: float = 0.85 if enemy.enemy_type == "briar_warden" else 0.58
		var h_height: float = 1.9 if enemy.enemy_type == "briar_warden" else 1.35
		hurtbox.configure_shape(h_radius, h_height, Vector3(0.0, h_height * 0.5, 0.0))

	if enemy.get_node_or_null("StatusComponent") == null:
		var status_comp: StatusComponent = StatusComponent.new()
		status_comp.name = "StatusComponent"
		enemy.add_child(status_comp)
		status_comp.set_owner_actor(enemy)

	var hitbox: Hitbox = enemy.get_node_or_null("EnemyHitbox") as Hitbox
	if hitbox == null:
		hitbox = Hitbox.new()
		hitbox.name = "EnemyHitbox"
		enemy.add_child(hitbox)
		hitbox.set_owner_actor(enemy)
	_enemy_hitboxes[enemy.actor_id] = hitbox


func _on_boss_reinforcement_requested(enemy_node: Node3D, wave_specs: Array) -> void:
	var enemy: EnemyBase = enemy_node as EnemyBase
	var z_id: Terms.ZoneId = enemy.zone_id if enemy != null else Terms.ZoneId.SUNLIT_MEADOW
	var typed_specs: Array[Dictionary] = []
	for item: Variant in wave_specs:
		if item is Dictionary:
			typed_specs.append(item as Dictionary)
	var wave_id: String = (enemy.enemy_id + "_phase2") if enemy != null else "boss_phase2"
	trigger_reinforcement_wave(wave_id, typed_specs, z_id)


func _on_managed_enemy_defeated(
	enemy_node: Node3D,
	_enemy_id: String,
	_is_objective_target: bool,
	_world_pos: Vector3
) -> void:
	var enemy: EnemyBase = enemy_node as EnemyBase
	if enemy == null:
		return
	_enemy_hitboxes.erase(enemy.actor_id)
	_active_reinforcements.erase(enemy)
	var z_key: int = int(enemy.zone_id)
	if _active_zone_enemies.has(z_key):
		(_active_zone_enemies[z_key] as Array).erase(enemy)


func _on_managed_enemy_attack(
	enemy_node: Node3D,
	attack_data: Dictionary,
	origin: Vector3,
	facing: Vector3
) -> void:
	var enemy: EnemyBase = enemy_node as EnemyBase
	if enemy == null or not is_instance_valid(enemy):
		return
	var parent_node: Node3D = _get_spawn_parent()
	if parent_node == null:
		return

	var stats: Dictionary = enemy.get_combat_stats()
	var flat_facing: Vector3 = Vector3(facing.x, 0.0, facing.z)
	flat_facing = flat_facing.normalized() if flat_facing.length_squared() > 0.001 else Vector3.FORWARD

	var packet: CombatTypes.DamagePacket = CombatTypes.DamagePacket.new()
	packet.attacker_id = enemy.actor_id
	packet.attacker_team = Terms.Team.ENEMIES
	packet.combat_category = int(attack_data.get("combat_category", int(Terms.CombatCategory.MELEE))) as Terms.CombatCategory
	packet.damage_type = int(attack_data.get("damage_type", int(Terms.DamageType.PHYSICAL))) as Terms.DamageType
	packet.base_amount = float(attack_data.get("damage", 10.0))
	packet.crit_chance = float(stats.get("crit_chance", 0.05))
	packet.crit_multiplier = 2.0
	packet.allow_friendly_fire = false
	if bool(attack_data.get("applies_poison", false)):
		packet.status_effects.append(
			CombatTypes.StatusInstance.new(Terms.StatusEffectType.POISON, 4.0, 2.5, enemy.actor_id)
		)

	if bool(attack_data.get("is_ranged", false)):
		var proj: CombatProjectile = CombatProjectile.new()
		parent_node.add_child(proj)
		proj.setup(
			"enemy_thorn",
			origin + flat_facing * 0.75,
			flat_facing,
			11.5,
			packet,
			stats,
			enemy,
			float(attack_data.get("range", 9.5)),
			0
		)
	else:
		var hitbox: Hitbox = _enemy_hitboxes.get(enemy.actor_id, null) as Hitbox
		var radius: float = float(attack_data.get("radius", 1.4))
		var atk_range: float = float(attack_data.get("range", 2.2))
		var is_aoe: bool = bool(attack_data.get("is_aoe", false))
		var kb: float = float(attack_data.get("knockback_force", 5.0))
		if hitbox != null:
			var offset: Vector3 = Vector3(0.0, 0.75, 0.0) if is_aoe else flat_facing * (atk_range * 0.45) + Vector3(0.0, 0.75, 0.0)
			hitbox.configure_sphere(radius, offset)
			hitbox.activate(packet, 0.22, stats, enemy, kb)
