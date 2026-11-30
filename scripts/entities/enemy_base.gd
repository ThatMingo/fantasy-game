class_name EnemyBase
extends CharacterBody3D
## Stylized low-poly 3D enemy supporting 6 distinct archetypes
## (bramble_slime, bandit_ferret, thorn_boar, moss_archer, stone_badger,
## briar_warden), Elite modifier, multi-phase boss, telegraphed attacks,
## Zone leave/return respawning, Main Objective tracking, and Actor interface.

signal enemy_attack_triggered(
	enemy_node: Node3D,
	attack_data: Dictionary,
	origin: Vector3,
	facing: Vector3
)
signal enemy_defeated(
	enemy_node: Node3D,
	enemy_id: String,
	is_objective_target: bool,
	world_pos: Vector3
)
signal boss_phase_changed(enemy_node: Node3D, new_phase: int)
signal reinforcement_wave_requested(enemy_node: Node3D, spawn_specs: Array)

enum AIState {
	IDLE,
	CHASE,
	WINDUP,
	ATTACK_RECOVER,
	CHARGE,
	STAGGERED,
	DEFEATED,
}

const GRAVITY: float = 24.0
const AGGRO_RANGE: float = 14.0
const LEASH_RANGE: float = 20.0

@export var enemy_type: String = "bramble_slime"
@export var enemy_id: String = ""
@export var is_objective_target: bool = false
@export var is_elite: bool = false
@export var is_boss: bool = false
@export var is_story_boss: bool = false
@export var is_reinforcement: bool = false
@export var zone_id: Terms.ZoneId = Terms.ZoneId.SUNLIT_MEADOW
var leash_bounds: AABB = AABB()

var actor_id: int = 1000
var team: Terms.Team = Terms.Team.ENEMIES
var display_name: String = "Bramble Slime"
var boss_phase: int = 1
var max_hp: float = 45.0
var hp: float = 45.0
var move_speed: float = 3.2
var attack_damage: float = 10.0
var attack_range: float = 2.0
var windup_duration: float = 0.55
var attack_cooldown: float = 1.4
var damage_type: Terms.DamageType = Terms.DamageType.PHYSICAL
var combat_category: Terms.CombatCategory = Terms.CombatCategory.MELEE
var defense_stat: float = 1.0

var visual: AnimalVisual = null
var ai_state: AIState = AIState.IDLE

var _spawn_origin: Vector3 = Vector3.ZERO
var _facing_dir: Vector3 = Vector3(0.0, 0.0, 1.0)
var _speed_multiplier: float = 1.0
var _is_confused: bool = false
var _state_timer: float = 0.0
var _cooldown_timer: float = 0.0
var _stagger_timer: float = 0.0
var _knockback_velocity: Vector3 = Vector3.ZERO
var _charge_dir: Vector3 = Vector3.ZERO
var _target_player: Node3D = null
var _defeated_handled: bool = false
var _warden_sweep_toggle: bool = false
var _phase_2_triggered: bool = false
var _confused_timer: float = 0.0
var _confused_dir: Vector3 = Vector3(1.0, 0.0, 0.0)


func _ready() -> void:
	collision_layer = Terms.LAYER_ENEMY
	collision_mask = Terms.LAYER_WORLD | Terms.LAYER_PLAYER | Terms.LAYER_ENEMY
	floor_max_angle = deg_to_rad(48.0)
	add_to_group("enemies")
	_spawn_origin = global_position
	actor_id = int(abs(get_instance_id()) % 100000) + 1000
	_ensure_collider()
	configure(enemy_type, enemy_id, is_objective_target, is_elite)


func configure(
	p_type: String,
	p_enemy_id: String = "",
	p_is_objective: bool = false,
	p_is_elite: bool = false
) -> void:
	enemy_type = p_type
	if not p_enemy_id.is_empty():
		enemy_id = p_enemy_id
	elif enemy_id.is_empty():
		enemy_id = "%s_%d" % [enemy_type, actor_id]

	is_objective_target = p_is_objective or (enemy_type == "briar_warden")
	is_elite = is_elite or p_is_elite
	is_boss = is_boss or (enemy_type == "briar_warden")
	boss_phase = 1
	_phase_2_triggered = false

	# Respect WorldState.defeated_enemy_ids & defeated_story_bosses so defeated enemies never auto-respawn mid-visit
	if not is_reinforcement and (WorldState.defeated_enemy_ids.has(enemy_id) or (is_story_boss and WorldState.is_story_boss_defeated(enemy_id))):
		_defeated_handled = true
		ai_state = AIState.DEFEATED
		queue_free()
		return

	if not is_reinforcement and not enemy_id.is_empty():
		WorldState.register_enemy_zone(enemy_id, zone_id)

	if visual == null:
		visual = AnimalVisual.new()
		visual.name = "AnimalVisual"
		add_child(visual)

	var base_scale: Vector3 = Vector3.ONE
	match enemy_type:
		"bramble_slime":
			display_name = "Bramble Slime"
			max_hp = 45.0
			move_speed = 3.1
			attack_damage = 10.0
			attack_range = 1.9
			windup_duration = 0.50
			attack_cooldown = 1.4
			damage_type = Terms.DamageType.EARTH
			combat_category = Terms.CombatCategory.MELEE
			defense_stat = 1.0
			visual.setup_slime(Color(0.42, 0.72, 0.34), Color(0.22, 0.50, 0.22), is_elite)
			base_scale = Vector3.ONE
		"bandit_ferret":
			display_name = "Bandit Ferret"
			max_hp = 55.0
			move_speed = 3.9
			attack_damage = 11.0
			attack_range = 7.8
			windup_duration = 0.55
			attack_cooldown = 1.7
			damage_type = Terms.DamageType.PHYSICAL
			combat_category = Terms.CombatCategory.RANGED
			defense_stat = 1.0
			visual.setup_species(Terms.SpeciesId.FOX, Color(0.28, 0.24, 0.30), Color(0.56, 0.22, 0.24), false, is_elite, true)
			visual.set_weapon("hunters_bow")
			base_scale = Vector3(0.95, 0.95, 0.95)
		"thorn_boar":
			display_name = "Thorn Boar"
			max_hp = 85.0
			move_speed = 3.4
			attack_damage = 16.0
			attack_range = 6.2
			windup_duration = 0.65
			attack_cooldown = 2.1
			damage_type = Terms.DamageType.PHYSICAL
			combat_category = Terms.CombatCategory.MELEE
			defense_stat = 2.0
			visual.setup_species(Terms.SpeciesId.BOAR, Color(0.40, 0.28, 0.22), Color(0.42, 0.54, 0.26), false, is_elite, false)
			visual.set_weapon("enemy_club")
			base_scale = Vector3(1.12, 1.12, 1.12)
		"moss_archer":
			display_name = "Moss Archer"
			max_hp = 60.0
			move_speed = 3.5
			attack_damage = 9.0
			attack_range = 9.5
			windup_duration = 0.60
			attack_cooldown = 2.0
			damage_type = Terms.DamageType.WIND
			combat_category = Terms.CombatCategory.RANGED
			defense_stat = 1.5
			var archer_species: Terms.SpeciesId = Terms.SpeciesId.RABBIT if ("rabbit" in enemy_id.to_lower()) else Terms.SpeciesId.OWL
			visual.setup_species(archer_species, Color(0.26, 0.44, 0.28), Color(0.56, 0.82, 0.44), false, is_elite, false)
			visual.set_weapon("frost_longbow" if archer_species == Terms.SpeciesId.OWL else "hunters_bow")
			base_scale = Vector3(0.98, 0.98, 0.98)
		"stone_badger":
			display_name = "Stone Badger"
			max_hp = 115.0
			move_speed = 2.7
			attack_damage = 20.0
			attack_range = 2.6
			windup_duration = 0.72
			attack_cooldown = 2.2
			damage_type = Terms.DamageType.EARTH
			combat_category = Terms.CombatCategory.MELEE
			defense_stat = 4.5
			visual.setup_species(Terms.SpeciesId.BADGER, Color(0.38, 0.40, 0.44), Color(0.68, 0.56, 0.36), false, is_elite, false)
			visual.set_weapon("iron_greatsword")
			base_scale = Vector3(1.18, 1.18, 1.18)
		"briar_warden":
			display_name = "Briar Warden"
			max_hp = 185.0
			move_speed = 3.5
			attack_damage = 22.0
			attack_range = 3.2
			windup_duration = 0.70
			attack_cooldown = 1.9
			damage_type = Terms.DamageType.EARTH
			combat_category = Terms.CombatCategory.MELEE
			defense_stat = 3.0
			visual.setup_species(Terms.SpeciesId.STAG, Color(0.24, 0.34, 0.26), Color(0.32, 0.78, 0.44), false, true, false)
			visual.set_weapon("enemy_spear")
			base_scale = Vector3(1.42, 1.42, 1.42)
		_:
			display_name = "Meadow Critter"
			max_hp = 45.0
			move_speed = 3.2
			attack_damage = 10.0
			attack_range = 2.0
			visual.setup_slime(Color(0.40, 0.72, 0.34), Color(0.22, 0.54, 0.24), is_elite)

	if is_elite:
		display_name = "Elite " + display_name if not display_name.begins_with("Elite ") else display_name
		max_hp = roundf(max_hp * 1.65)
		attack_damage = roundf(attack_damage * 1.30)
		defense_stat += 1.5
		if enemy_type != "briar_warden":
			base_scale *= 1.14

	visual.scale = base_scale
	hp = max_hp
	_sync_visual_facing()


func _ensure_collider() -> void:
	if get_node_or_null("CollisionShape3D") != null:
		return
	var col: CollisionShape3D = CollisionShape3D.new()
	col.name = "CollisionShape3D"
	var shape: CapsuleShape3D = CapsuleShape3D.new()
	shape.radius = 0.42
	shape.height = 1.30
	col.shape = shape
	col.position = Vector3(0.0, 0.65, 0.0)
	add_child(col)


func _physics_process(delta: float) -> void:
	step_ai(delta)


func step_ai(delta: float) -> void:
	if WorldState.is_paused or ai_state == AIState.DEFEATED:
		return

	_cooldown_timer = maxf(0.0, _cooldown_timer - delta)
	_stagger_timer = maxf(0.0, _stagger_timer - delta)
	if _is_confused:
		_confused_timer -= delta
		if _confused_timer <= 0.0:
			_confused_timer = 0.65
			var base_vec: Vector3 = _facing_dir if _facing_dir.length_squared() > 0.01 else Vector3.FORWARD
			_confused_dir = Vector3(-base_vec.z, 0.0, base_vec.x).normalized()

	if _stagger_timer > 0.0:
		ai_state = AIState.STAGGERED
		if visual != null:
			visual.set_telegraph(false)
		velocity.x = lerpf(velocity.x, 0.0, clampf(delta * 8.0, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, 0.0, clampf(delta * 8.0, 0.0, 1.0))
		_apply_knockback_and_slide(delta)
		_update_visual(delta)
		return
	elif ai_state == AIState.STAGGERED:
		ai_state = AIState.IDLE

	_target_player = _find_nearest_living_player()
	var outside_leash_bounds: bool = leash_bounds.size.length_squared() > 0.01 and not leash_bounds.has_point(global_position)

	match ai_state:
		AIState.IDLE:
			if outside_leash_bounds:
				_return_toward_spawn(delta)
			else:
				velocity.x = lerpf(velocity.x, 0.0, clampf(delta * 10.0, 0.0, 1.0))
				velocity.z = lerpf(velocity.z, 0.0, clampf(delta * 10.0, 0.0, 1.0))
				if _target_player != null:
					ai_state = AIState.CHASE
		AIState.CHASE:
			if _target_player == null or outside_leash_bounds or global_position.distance_to(_spawn_origin) > LEASH_RANGE:
				_return_toward_spawn(delta)
			else:
				_chase_and_decide(delta)
		AIState.WINDUP:
			velocity.x = lerpf(velocity.x, 0.0, clampf(delta * 12.0, 0.0, 1.0))
			velocity.z = lerpf(velocity.z, 0.0, clampf(delta * 12.0, 0.0, 1.0))
			_state_timer -= delta
			if _is_confused:
				_facing_dir = _facing_dir.slerp(_confused_dir, clampf(delta * 8.0, 0.0, 1.0)).normalized()
			elif _target_player != null:
				var to_target: Vector3 = _target_player.global_position - global_position
				to_target.y = 0.0
				if to_target.length_squared() > 0.01:
					_facing_dir = _facing_dir.slerp(to_target.normalized(), clampf(delta * 6.0, 0.0, 1.0)).normalized()
			if _state_timer <= 0.0:
				_execute_attack()
		AIState.CHARGE:
			_state_timer -= delta
			var charge_speed: float = 9.4 * _speed_multiplier
			velocity.x = _charge_dir.x * charge_speed
			velocity.z = _charge_dir.z * charge_speed
			if _state_timer <= 0.0:
				ai_state = AIState.ATTACK_RECOVER
				_state_timer = 0.45
		AIState.ATTACK_RECOVER:
			velocity.x = lerpf(velocity.x, 0.0, clampf(delta * 10.0, 0.0, 1.0))
			velocity.z = lerpf(velocity.z, 0.0, clampf(delta * 10.0, 0.0, 1.0))
			_state_timer -= delta
			if _state_timer <= 0.0:
				ai_state = AIState.CHASE

	_apply_knockback_and_slide(delta)
	_sync_visual_facing()
	_update_visual(delta)


func _return_toward_spawn(_delta: float) -> void:
	var to_home: Vector3 = _spawn_origin - global_position
	to_home.y = 0.0
	if to_home.length() > 1.2:
		var dir: Vector3 = to_home.normalized()
		_facing_dir = dir
		velocity.x = dir.x * move_speed * 0.8
		velocity.z = dir.z * move_speed * 0.8
	else:
		velocity.x = 0.0
		velocity.z = 0.0
		ai_state = AIState.IDLE


func _chase_and_decide(delta: float) -> void:
	var to_target: Vector3 = _target_player.global_position - global_position
	to_target.y = 0.0
	var dist: float = to_target.length()
	if dist > AGGRO_RANGE * 1.25:
		ai_state = AIState.IDLE
		return

	var dir: Vector3 = to_target.normalized() if dist > 0.01 else _facing_dir
	var spd: float = move_speed * _speed_multiplier
	if _is_confused:
		# Disrupted movement & targeting: veer away/sideways and skip targeted windup
		dir = (_confused_dir - dir * 0.45).normalized()
		_facing_dir = _facing_dir.slerp(dir, clampf(delta * 9.0, 0.0, 1.0)).normalized()
		velocity.x = dir.x * spd * 0.85
		velocity.z = dir.z * spd * 0.85
		return

	_facing_dir = _facing_dir.slerp(dir, clampf(delta * 9.0, 0.0, 1.0)).normalized()

	if enemy_type == "bandit_ferret" or enemy_type == "moss_archer":
		# Nimble ranged enemies keep medium distance & sidestep
		var min_dist: float = 5.0 if enemy_type == "moss_archer" else 4.0
		if dist < min_dist:
			var strafe: Vector3 = Vector3(-dir.z, 0.0, dir.x) - dir * 0.6
			strafe = strafe.normalized()
			velocity.x = strafe.x * spd
			velocity.z = strafe.z * spd
		elif dist > attack_range * 0.9:
			velocity.x = dir.x * spd
			velocity.z = dir.z * spd
		else:
			var sidestep: Vector3 = Vector3(-dir.z, 0.0, dir.x)
			velocity.x = sidestep.x * spd * 0.55
			velocity.z = sidestep.z * spd * 0.55
	else:
		if dist > attack_range * 0.85:
			velocity.x = dir.x * spd
			velocity.z = dir.z * spd
		else:
			velocity.x = lerpf(velocity.x, 0.0, clampf(delta * 10.0, 0.0, 1.0))
			velocity.z = lerpf(velocity.z, 0.0, clampf(delta * 10.0, 0.0, 1.0))

	if dist <= attack_range and _cooldown_timer <= 0.0:
		_begin_windup(dir)


func _get_vfx_parent() -> Node:
	if is_inside_tree():
		if get_tree().current_scene != null:
			return get_tree().current_scene
		return get_parent()
	return get_parent()


func _begin_windup(dir: Vector3) -> void:
	ai_state = AIState.WINDUP
	_state_timer = windup_duration
	_charge_dir = dir.normalized()
	var glow_color: Color = Color(0.95, 0.36, 0.22) if enemy_type == "briar_warden" else Color(1.0, 0.72, 0.22)
	if visual != null:
		visual.set_telegraph(true, glow_color)
	if enemy_type in ["stone_badger", "briar_warden", "thorn_boar"] or is_elite:
		var vfx_p: Node = _get_vfx_parent()
		if vfx_p != null:
			var t_rad: float = 3.0 if enemy_type in ["stone_badger", "briar_warden"] else 1.8
			CombatVFX.spawn_telegraph_ring(vfx_p, global_position, glow_color, t_rad, windup_duration)
		if is_boss or is_elite:
			EventBus.sfx_requested.emit("enemy_windup", global_position)


func _execute_attack() -> void:
	if visual != null:
		visual.set_telegraph(false)
		visual.play_attack(3 if enemy_type == "briar_warden" else 1)

	_cooldown_timer = attack_cooldown
	var origin: Vector3 = global_position + Vector3(0.0, 0.7, 0.0)
	var attack_data: Dictionary = {}

	match enemy_type:
		"bramble_slime":
			attack_data = {
				"attack_id": "slime_lunge",
				"damage": attack_damage,
				"damage_type": damage_type,
				"combat_category": combat_category,
				"range": 2.1,
				"radius": 1.3,
				"is_ranged": false,
				"is_aoe": false,
				"knockback_force": 5.5,
				"applies_poison": false,
			}
			_knockback_velocity += _facing_dir * 4.5
			ai_state = AIState.ATTACK_RECOVER
			_state_timer = 0.35
		"bandit_ferret":
			attack_data = {
				"attack_id": "thorn_toss",
				"damage": attack_damage,
				"damage_type": damage_type,
				"combat_category": Terms.CombatCategory.RANGED,
				"range": 9.5,
				"radius": 0.45,
				"is_ranged": true,
				"is_aoe": false,
				"knockback_force": 3.5,
				"applies_poison": true,
			}
			ai_state = AIState.ATTACK_RECOVER
			_state_timer = 0.35
		"thorn_boar":
			attack_data = {
				"attack_id": "boar_charge",
				"damage": attack_damage,
				"damage_type": damage_type,
				"combat_category": Terms.CombatCategory.MELEE,
				"range": 3.2,
				"radius": 1.6,
				"is_ranged": false,
				"is_aoe": false,
				"knockback_force": 9.0,
				"applies_poison": false,
			}
			ai_state = AIState.CHARGE
			_state_timer = 0.42
		"moss_archer":
			attack_data = {
				"attack_id": "moss_volley",
				"damage": attack_damage,
				"damage_type": damage_type,
				"combat_category": Terms.CombatCategory.RANGED,
				"range": 10.5,
				"radius": 0.45,
				"is_ranged": true,
				"is_aoe": false,
				"is_volley": true,
				"volley_count": 3,
				"knockback_force": 3.0,
				"applies_poison": false,
			}
			ai_state = AIState.ATTACK_RECOVER
			_state_timer = 0.45
			for spread_deg: float in [-16.0, 0.0, 16.0]:
				var volley_dir: Vector3 = _facing_dir.rotated(Vector3.UP, deg_to_rad(spread_deg)).normalized()
				enemy_attack_triggered.emit(self, attack_data, origin, volley_dir)
			return
		"stone_badger":
			attack_data = {
				"attack_id": "badger_heavy_slam",
				"damage": attack_damage,
				"damage_type": damage_type,
				"combat_category": Terms.CombatCategory.MELEE,
				"range": 3.0,
				"radius": 3.0,
				"is_ranged": false,
				"is_aoe": true,
				"knockback_force": 11.0,
				"applies_poison": false,
			}
			ai_state = AIState.ATTACK_RECOVER
			_state_timer = 0.55
			if is_inside_tree():
				var vfx_p: Node = get_tree().current_scene if get_tree().current_scene != null else get_parent()
				if vfx_p != null:
					CombatVFX.spawn_shockwave_ring(vfx_p, global_position, Terms.damage_type_color(Terms.DamageType.EARTH), 3.0)
		"briar_warden":
			_warden_sweep_toggle = not _warden_sweep_toggle
			attack_data = {
				"attack_id": "warden_slam" if _warden_sweep_toggle else "warden_thorn_sweep",
				"damage": attack_damage * (1.15 if boss_phase >= 2 else 1.0),
				"damage_type": damage_type,
				"combat_category": Terms.CombatCategory.MELEE,
				"range": 3.8,
				"radius": (3.2 if boss_phase >= 2 else 2.8) if _warden_sweep_toggle else 2.5,
				"is_ranged": false,
				"is_aoe": _warden_sweep_toggle or boss_phase >= 2,
				"knockback_force": 10.5,
				"applies_poison": not _warden_sweep_toggle,
			}
			ai_state = AIState.ATTACK_RECOVER
			_state_timer = 0.44 if boss_phase >= 2 else 0.50
			if _warden_sweep_toggle:
				var vfx_bw: Node = _get_vfx_parent()
				if vfx_bw != null:
					CombatVFX.spawn_shockwave_ring(vfx_bw, global_position, Color(0.36, 0.88, 0.48), 3.2 if boss_phase >= 2 else 2.8)
		_:
			attack_data = {
				"attack_id": "basic_strike",
				"damage": attack_damage,
				"damage_type": damage_type,
				"combat_category": combat_category,
				"range": 2.0,
				"radius": 1.2,
				"is_ranged": false,
				"is_aoe": false,
				"knockback_force": 4.0,
				"applies_poison": false,
			}
			ai_state = AIState.ATTACK_RECOVER
			_state_timer = 0.35

	enemy_attack_triggered.emit(self, attack_data, origin, _facing_dir)


func _find_nearest_living_player() -> Node3D:
	if not is_inside_tree():
		return null
	var best: Node3D = null
	var best_dist: float = AGGRO_RANGE
	for node: Node in get_tree().get_nodes_in_group("players"):
		if not (node is Node3D) or not is_instance_valid(node):
			continue
		if node.has_method("is_downed") and bool(node.call("is_downed")):
			continue
		var p3d: Node3D = node as Node3D
		if leash_bounds.size.length_squared() > 0.01 and not leash_bounds.has_point(p3d.global_position):
			continue
		if zone_id == Terms.ZoneId.SUNLIT_MEADOW and p3d.global_position.z < 19.5:
			continue
		var dist: float = global_position.distance_to(p3d.global_position)
		if dist <= best_dist:
			best_dist = dist
			best = p3d
	return best


func _apply_knockback_and_slide(delta: float) -> void:
	if _knockback_velocity.length_squared() > 0.01:
		velocity.x += _knockback_velocity.x
		velocity.z += _knockback_velocity.z
		_knockback_velocity = _knockback_velocity.lerp(Vector3.ZERO, clampf(delta * 10.0, 0.0, 1.0))
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif velocity.y < 0.0:
		velocity.y = -0.1
	move_and_slide()


func _sync_visual_facing() -> void:
	if visual != null and _facing_dir.length_squared() > 0.001:
		visual.rotation.y = atan2(-_facing_dir.x, -_facing_dir.z)


func _update_visual(delta: float) -> void:
	if visual == null:
		return
	var horiz_speed: float = Vector2(velocity.x, velocity.z).length()
	visual.update_animation(delta, {
		"speed_ratio": horiz_speed / maxf(1.0, move_speed),
		"is_sprinting": ai_state == AIState.CHARGE,
		"is_blocking": false,
		"is_downed": ai_state == AIState.DEFEATED,
		"is_confused": _is_confused,
		"is_staggered": _stagger_timer > 0.0,
	})


func _handle_defeat(packet: CombatTypes.DamagePacket = null) -> void:
	if _defeated_handled:
		return
	_defeated_handled = true
	ai_state = AIState.DEFEATED
	if visual != null:
		visual.set_telegraph(false)
	var is_practice: bool = has_meta("is_practice_enemy") and bool(get_meta("is_practice_enemy"))
	if not is_practice and not is_reinforcement and not enemy_id.is_empty():
		WorldState.register_enemy_zone(enemy_id, zone_id)
		WorldState.defeated_enemy_ids[enemy_id] = int(zone_id)
		if is_story_boss:
			WorldState.mark_story_boss_defeated(enemy_id)
	if not is_practice and is_objective_target:
		WorldState.advance_main_objective(1)

	# Award personal Gold & XP to active players nearby / attacker (Training Grounds gives 0 rewards)
	if not is_practice:
		var killer_id: int = packet.attacker_id if packet != null else 0
		var gold_reward: int = 18 if enemy_type == "briar_warden" else 7
		var xp_reward: int = 35 if enemy_type == "briar_warden" else 12
		if CoopSession.get_player(killer_id) != null:
			CoopSession.award_personal_loot(killer_id, {
				"id": "enemy_bounty_" + enemy_type,
				"name": display_name + " Bounty",
				"type": "currency",
				"gold": gold_reward,
				"xp": xp_reward,
			})

	var vfx_p: Node = _get_vfx_parent()
	if vfx_p != null:
		var puff_col: Color = visual._base_fur_color if visual != null else Color(0.86, 0.80, 0.68)
		CombatVFX.spawn_defeat_puff(vfx_p, global_position, puff_col)
	enemy_defeated.emit(self, enemy_id, is_objective_target, global_position)
	EventBus.sfx_requested.emit("enemy_defeat", global_position)
	queue_free()


# ---------------------------------------------------------------------------
# Actor Combat Contract
# ---------------------------------------------------------------------------

func get_combat_stats() -> Dictionary:
	return {
		"attributes": {
			"defense": defense_stat,
			"evasion": 1.0 if enemy_type == "bandit_ferret" else 0.0,
		},
		"defense": defense_stat,
		"evasion": 1.0 if enemy_type == "bandit_ferret" else 0.0,
		"crit_chance": 0.05,
		"crit_damage": 0.0,
		"attack_speed": 1.0,
	}


func is_blocking() -> bool:
	return false


func is_parry_window() -> bool:
	return false


func is_invulnerable() -> bool:
	return ai_state == AIState.DEFEATED


func is_downed() -> bool:
	return ai_state == AIState.DEFEATED


func get_facing_dir() -> Vector3:
	return _facing_dir


func apply_damage_result(result: CombatTypes.DamageResult, packet: CombatTypes.DamagePacket = null) -> void:
	if result == null or ai_state == AIState.DEFEATED:
		return
	if result.was_friendly_blocked or result.was_evaded:
		return
	if result.final_amount > 0.0:
		hp = maxf(0.0, hp - result.final_amount)
		if visual != null:
			visual.play_hurt()
		var vfx_p: Node = _get_vfx_parent()
		if vfx_p != null:
			var spark_pos: Vector3 = result.hit_position if result.hit_position != Vector3.ZERO else (global_position + Vector3(0.0, 0.85, 0.0))
			var spark_col: Color = Terms.damage_type_color(result.damage_type)
			CombatVFX.spawn_hit_spark(vfx_p, spark_pos, spark_col, result.was_crit)
		EventBus.sfx_requested.emit("enemy_hit", global_position)
		if hp <= 0.0:
			result.target_downed = true
			_handle_defeat(packet)
			return
		if packet != null and packet.source_ability_id == "heavy_attack":
			apply_stagger(0.75)
		if enemy_type == "briar_warden" and not _phase_2_triggered and hp <= max_hp * 0.50:
			_trigger_briar_warden_phase_2()
		if packet != null:
			ElementalInteractions.on_damage_received(self, packet, result)


func _trigger_briar_warden_phase_2() -> void:
	if _phase_2_triggered or ai_state == AIState.DEFEATED:
		return
	_phase_2_triggered = true
	boss_phase = 2
	move_speed *= 1.18
	attack_cooldown *= 0.85

	var origin: Vector3 = global_position + Vector3(0.0, 0.7, 0.0)
	var shockwave_data: Dictionary = {
		"attack_id": "warden_phase2_shockwave",
		"damage": attack_damage * 1.25,
		"damage_type": Terms.DamageType.EARTH,
		"combat_category": Terms.CombatCategory.MELEE,
		"range": 4.8,
		"radius": 4.8,
		"is_ranged": false,
		"is_aoe": true,
		"knockback_force": 11.5,
		"applies_poison": false,
	}
	if is_inside_tree():
		var vfx_p: Node = get_tree().current_scene if get_tree().current_scene != null else get_parent()
		if vfx_p != null:
			CombatVFX.spawn_shockwave_ring(vfx_p, global_position, Color(0.75, 0.48, 0.96), 4.8)

	enemy_attack_triggered.emit(self, shockwave_data, origin, _facing_dir)
	boss_phase_changed.emit(self, 2)

	var wave_specs: Array[Dictionary] = [
		{
			"id": "%s_reinforce_1" % enemy_id,
			"enemy_type": "bramble_slime",
			"position": global_position + Vector3(-2.6, 0.0, 1.8),
			"is_reinforcement": true,
		},
		{
			"id": "%s_reinforce_2" % enemy_id,
			"enemy_type": "bandit_ferret",
			"position": global_position + Vector3(2.6, 0.0, 1.8),
			"is_reinforcement": true,
		},
	]
	reinforcement_wave_requested.emit(self, wave_specs)


func apply_heal(amount: float, _source_player_id: int = -1) -> void:
	if ai_state == AIState.DEFEATED or amount <= 0.0:
		return
	hp = minf(max_hp, hp + amount)


func apply_stagger(duration: float) -> void:
	if ai_state == AIState.DEFEATED:
		return
	_stagger_timer = maxf(_stagger_timer, duration)
	if visual != null:
		visual.set_telegraph(false)


func apply_knockback(impulse: Vector3) -> void:
	_knockback_velocity += Vector3(impulse.x, 0.0, impulse.z)


func set_speed_multiplier(mult: float) -> void:
	_speed_multiplier = clampf(mult, 0.15, 2.5)


func set_confused(confused: bool) -> void:
	_is_confused = confused
	if _is_confused and _confused_timer <= 0.0:
		_confused_timer = 0.65
		var base_vec: Vector3 = _facing_dir if _facing_dir.length_squared() > 0.01 else Vector3.FORWARD
		_confused_dir = Vector3(-base_vec.z, 0.0, base_vec.x).normalized()


func is_confused() -> bool:
	return _is_confused


func is_staggered() -> bool:
	return _stagger_timer > 0.0
