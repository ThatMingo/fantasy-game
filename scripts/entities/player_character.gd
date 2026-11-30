class_name PlayerCharacter
extends CharacterBody3D
## Controllable co-op adventurer (Network-Play-ready PlayerInputFrame consumer)
## supporting camera-relative isometric movement, Tap Dodge with i-frames,
## zero-Stamina Sprint, Block/Parry, 3-hit combos, Active Abilities, Healing
## Potions, Drop Item, Downed/Revive, and the full Actor combat interface.

signal basic_attack_triggered(
	player_node: Node3D,
	weapon_def: CombatTypes.WeaponDef,
	combo_step: int,
	origin: Vector3,
	facing: Vector3
)
signal heavy_attack_triggered(
	player_node: Node3D,
	weapon_def: CombatTypes.WeaponDef,
	origin: Vector3,
	facing: Vector3
)
signal ability_triggered(
	player_node: Node3D,
	slot_idx: int,
	origin: Vector3,
	facing: Vector3
)
signal synergy_requested(
	player_node: Node3D,
	origin: Vector3,
	facing: Vector3
)
signal weapon_changed(player_node: Node3D, weapon_id: String)
signal revive_progress_changed(player_node: Node3D, progress: float)

const BASE_WALK_SPEED: float = 5.4
const SPRINT_MULTIPLIER: float = 1.45
const DODGE_SPEED: float = 13.5
const DODGE_DURATION: float = 0.26
const DODGE_STAMINA_COST: float = 18.0
const DODGE_COOLDOWN: float = 0.14
const PARRY_WINDOW_DURATION: float = 0.20
const COMBO_RESET_TIME: float = 0.78
const HEAVY_HOLD_THRESHOLD: float = 0.38
const HEAVY_STAGGER_DURATION: float = 0.75
const HEAVY_KNOCKBACK_SPEED: float = 9.5
const INTERACT_RANGE: float = 2.4
const REVIVE_DURATION: float = 1.8
const POTION_HEAL_FRACTION: float = 0.45
const STAMINA_REGEN_RATE: float = 20.0
const STAMINA_REGEN_DELAY: float = 0.55
const MANA_REGEN_RATE: float = 5.5
const GRAVITY: float = 24.0

@export var player_id: int = 0
@export var camera_yaw_deg: float = 45.0
@export var auto_read_input: bool = true

var actor_id: int = 0
var team: Terms.Team = Terms.Team.PLAYERS
var profile: CoopSession.PlayerProfile = null
var visual: AnimalVisual = null
var revive_progress: float = 0.0

var _facing_dir: Vector3 = Vector3(0.0, 0.0, -1.0)
var _speed_multiplier: float = 1.0
var _is_confused: bool = false
var _is_sprinting: bool = false
var _is_blocking: bool = false

var _dodge_timer: float = 0.0
var _dodge_cooldown_timer: float = 0.0
var _dodge_dir: Vector3 = Vector3(0.0, 0.0, -1.0)
var _invuln_timer: float = 0.0
var _parry_timer: float = 0.0
var _stagger_timer: float = 0.0
var _attack_cooldown_timer: float = 0.0
var _combo_reset_timer: float = 0.0
var _combo_step: int = 0
var _attack_hold_timer: float = 0.0
var _stamina_regen_delay_timer: float = 0.0
var _knockback_velocity: Vector3 = Vector3.ZERO
var _drop_counter: int = 0
var _hitstop_timer: float = 0.0
var _dodge_mid_puff_spawned: bool = false
var _sprint_puff_timer: float = 0.0
var _last_safe_pos: Vector3 = Vector3(0.0, 0.25, -2.0)


func _ready() -> void:
	collision_layer = Terms.LAYER_PLAYER
	collision_mask = Terms.LAYER_WORLD | Terms.LAYER_ENEMY
	floor_max_angle = deg_to_rad(48.0)
	add_to_group("players")
	_ensure_collider()
	setup(player_id)
	if not EventBus.damage_dealt.is_connected(_on_event_damage_dealt):
		EventBus.damage_dealt.connect(_on_event_damage_dealt)
	if not EventBus.character_leveled_up.is_connected(_on_character_leveled_up):
		EventBus.character_leveled_up.connect(_on_character_leveled_up)
	if not EventBus.quest_updated.is_connected(_on_quest_updated):
		EventBus.quest_updated.connect(_on_quest_updated)
	if not EventBus.sfx_requested.is_connected(_on_sfx_requested_vfx):
		EventBus.sfx_requested.connect(_on_sfx_requested_vfx)


func _exit_tree() -> void:
	if EventBus.damage_dealt.is_connected(_on_event_damage_dealt):
		EventBus.damage_dealt.disconnect(_on_event_damage_dealt)
	if EventBus.character_leveled_up.is_connected(_on_character_leveled_up):
		EventBus.character_leveled_up.disconnect(_on_character_leveled_up)
	if EventBus.quest_updated.is_connected(_on_quest_updated):
		EventBus.quest_updated.disconnect(_on_quest_updated)
	if EventBus.sfx_requested.is_connected(_on_sfx_requested_vfx):
		EventBus.sfx_requested.disconnect(_on_sfx_requested_vfx)


func setup(p_player_id: int) -> void:
	player_id = p_player_id
	actor_id = p_player_id
	team = Terms.Team.PLAYERS

	profile = CoopSession.get_player(player_id)
	if profile == null:
		profile = CoopSession.PlayerProfile.new()
		profile.player_id = player_id
		profile.display_name = "Player " + str(player_id + 1)
		profile.species = Terms.SpeciesId.FOX if player_id == 0 else Terms.SpeciesId.CAT
		profile.accent_color = Color(0.95, 0.52, 0.24) if player_id == 0 else Color(0.38, 0.78, 0.72)

	if visual == null:
		visual = AnimalVisual.new()
		visual.name = "AnimalVisual"
		add_child(visual)

	var tunic_color: Color = Color(0.28, 0.44, 0.34) if player_id == 0 else Color(0.28, 0.38, 0.54)
	visual.setup_species(
		profile.species,
		tunic_color,
		profile.accent_color,
		true
	)
	visual.set_weapon(profile.weapon_id)
	_sync_visual_facing()


func _ensure_collider() -> void:
	if get_node_or_null("CollisionShape3D") != null:
		return
	var col: CollisionShape3D = CollisionShape3D.new()
	col.name = "CollisionShape3D"
	var shape: CapsuleShape3D = CapsuleShape3D.new()
	shape.radius = 0.36
	shape.height = 1.24
	col.shape = shape
	col.position = Vector3(0.0, 0.62, 0.0)
	add_child(col)


func _physics_process(delta: float) -> void:
	if WorldState.is_paused:
		return
	if not auto_read_input:
		if profile != null and not is_downed():
			_regenerate_health(delta)
		return
	if _hitstop_timer > 0.0:
		_hitstop_timer = maxf(0.0, _hitstop_timer - delta)
		return
	var frame: PlayerInputFrame = InputRouter.get_input_frame(player_id)
	apply_input_frame(frame, delta)


func _trigger_hitstop(duration: float) -> void:
	if auto_read_input and duration > _hitstop_timer:
		_hitstop_timer = duration


func _on_event_damage_dealt(target_id: int, packet: CombatTypes.DamagePacket, result: CombatTypes.DamageResult) -> void:
	if result == null:
		return
	if target_id == actor_id:
		if result.was_parried:
			if visual != null:
				visual.play_parry()
			_trigger_hitstop(0.045)
		elif result.was_blocked:
			EventBus.sfx_requested.emit("block", global_position)
	elif packet != null and packet.attacker_team == Terms.Team.PLAYERS and packet.attacker_id == player_id:
		if result.was_crit or packet.source_ability_id == "heavy_attack":
			_trigger_hitstop(0.036)


func _on_character_leveled_up(p_id: int, _new_level: int, _unspent: int) -> void:
	if p_id != player_id or not is_inside_tree():
		return
	var vfx_p: Node = _get_vfx_parent()
	if vfx_p != null:
		CombatVFX.spawn_level_up_burst(vfx_p, global_position)


func _on_quest_updated(_quest_id: String, status: String, _progress: int, _target: int) -> void:
	if status != "completed" or player_id != 0 or not is_inside_tree():
		return
	var vfx_p: Node = _get_vfx_parent()
	if vfx_p != null:
		CombatVFX.spawn_celebration_sparkle(vfx_p, global_position)


func _on_sfx_requested_vfx(sfx_id: String, world_pos: Vector3) -> void:
	if sfx_id != "chest" or player_id != 0 or not is_inside_tree():
		return
	if world_pos.distance_to(global_position) <= 4.5:
		var vfx_p: Node = _get_vfx_parent()
		if vfx_p != null:
			CombatVFX.spawn_celebration_sparkle(vfx_p, world_pos)


func apply_input_frame(frame: PlayerInputFrame, delta: float) -> void:
	if profile == null:
		setup(player_id)
	if frame == null or delta <= 0.0:
		return

	_tick_timers(delta)

	if is_downed():
		_is_sprinting = false
		_is_blocking = false
		_parry_timer = 0.0
		velocity.x = lerpf(velocity.x, 0.0, clampf(delta * 12.0, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, 0.0, clampf(delta * 12.0, 0.0, 1.0))
		_apply_gravity_and_slide(delta)
		_update_visual(delta)
		return

	# Regenerate Mana & Stamina when not actively spending Stamina
	_regenerate_resources(delta)

	# Weapon switch & Drop item & Potion
	if frame.weapon_switch_just_pressed:
		var new_weapon_id: String = CoopSession.switch_player_weapon(player_id)
		if not new_weapon_id.is_empty():
			if visual != null:
				visual.set_weapon(new_weapon_id)
			weapon_changed.emit(self, new_weapon_id)

	if frame.potion_just_pressed:
		_use_healing_potion()

	if frame.drop_item_just_pressed:
		_drop_item()

	# Interact / Revive Downed teammate
	_handle_interact(frame, delta)

	# Compute camera-relative movement & aim vectors
	var move_input: Vector2 = frame.move_axis
	if _is_confused:
		move_input = -move_input
	var world_dir: Vector3 = camera_relative_dir(move_input)
	var aim_dir: Vector3 = camera_relative_dir(frame.aim_axis)

	# Block & Parry
	if frame.block_just_pressed:
		_is_blocking = true
		_parry_timer = PARRY_WINDOW_DURATION
	elif frame.block_held:
		if not _is_blocking:
			_parry_timer = PARRY_WINDOW_DURATION
		_is_blocking = true
	else:
		_is_blocking = false
		_parry_timer = 0.0

	# Tap Dodge (consumes Stamina + grants brief i-frames)
	if frame.dodge_just_pressed and _dodge_timer <= 0.0 and _dodge_cooldown_timer <= 0.0 and _stagger_timer <= 0.0:
		if profile.stamina >= DODGE_STAMINA_COST:
			profile.stamina = maxf(0.0, profile.stamina - DODGE_STAMINA_COST)
			_stamina_regen_delay_timer = STAMINA_REGEN_DELAY
			_dodge_timer = DODGE_DURATION
			_dodge_cooldown_timer = DODGE_COOLDOWN
			_invuln_timer = maxf(_invuln_timer, DODGE_DURATION)
			_dodge_dir = world_dir.normalized() if world_dir.length_squared() > 0.01 else _facing_dir
			_facing_dir = _dodge_dir
			_is_blocking = false
			_parry_timer = 0.0
			_dodge_mid_puff_spawned = false
			if visual != null:
				visual.play_dodge()
			var vfx_p: Node = _get_vfx_parent()
			if vfx_p != null:
				CombatVFX.spawn_dodge_puff(vfx_p, global_position, _dodge_dir)
			EventBus.sfx_requested.emit("dodge", global_position)

	# Movement velocity
	_is_sprinting = false
	if _dodge_timer > 0.0:
		if not _dodge_mid_puff_spawned and _dodge_timer <= DODGE_DURATION * 0.52:
			_dodge_mid_puff_spawned = true
			var vfx_mid: Node = _get_vfx_parent()
			if vfx_mid != null:
				CombatVFX.spawn_dodge_puff(vfx_mid, global_position, _dodge_dir)
		velocity.x = _dodge_dir.x * DODGE_SPEED
		velocity.z = _dodge_dir.z * DODGE_SPEED
	elif _stagger_timer > 0.0:
		velocity.x = lerpf(velocity.x, 0.0, clampf(delta * 8.0, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, 0.0, clampf(delta * 8.0, 0.0, 1.0))
	else:
		var move_len: float = clampf(world_dir.length(), 0.0, 1.0)
		var speed: float = BASE_WALK_SPEED * _speed_multiplier
		if frame.sprint_active and move_len > 0.05 and not _is_blocking:
			_is_sprinting = true
			speed *= SPRINT_MULTIPLIER  # Sprinting consumes ZERO Stamina!
		elif _is_blocking:
			speed *= 0.55

		var desired_vel: Vector3 = Vector3.ZERO
		if move_len > 0.02:
			var move_norm: Vector3 = world_dir.normalized()
			desired_vel = move_norm * (speed * move_len)
			if not _is_blocking:
				_facing_dir = _facing_dir.slerp(move_norm, clampf(delta * 14.0, 0.0, 1.0)).normalized()

		var accel: float = 16.0 if move_len > 0.02 else 14.0
		velocity.x = lerpf(velocity.x, desired_vel.x, clampf(delta * accel, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, desired_vel.z, clampf(delta * accel, 0.0, 1.0))

	# Add decaying knockback impulse
	if _knockback_velocity.length_squared() > 0.01:
		velocity.x += _knockback_velocity.x
		velocity.z += _knockback_velocity.z
		_knockback_velocity = _knockback_velocity.lerp(Vector3.ZERO, clampf(delta * 10.0, 0.0, 1.0))

	_apply_gravity_and_slide(delta)

	# Combat inputs (attacks & abilities) when not dodging/staggered
	if _dodge_timer <= 0.0 and _stagger_timer <= 0.0:
		if aim_dir.length_squared() > 0.04 and (frame.attack_just_pressed or frame.heavy_attack_just_pressed or frame.ability_1_just_pressed or frame.ability_2_just_pressed or frame.synergy_just_pressed):
			_facing_dir = aim_dir.normalized()

		var cast_origin: Vector3 = global_position + Vector3(0.0, 0.7, 0.0)
		if frame.synergy_just_pressed:
			if visual != null:
				visual.play_heavy_attack()
			synergy_requested.emit(self, cast_origin, _facing_dir)
		elif frame.ability_1_just_pressed:
			_play_ability_cast_feedback(0)
			ability_triggered.emit(self, 0, cast_origin, _facing_dir)
		elif frame.ability_2_just_pressed:
			_play_ability_cast_feedback(1)
			ability_triggered.emit(self, 1, cast_origin, _facing_dir)
		elif frame.heavy_attack_just_pressed:
			_attack_hold_timer = -999.0
			heavy_attack(cast_origin, _facing_dir)
		elif frame.attack_just_pressed or frame.attack_pressed:
			if frame.attack_just_pressed:
				_attack_hold_timer = 0.0
				if _attack_cooldown_timer <= 0.0:
					_perform_basic_attack(cast_origin)
			elif _attack_hold_timer >= 0.0:
				_attack_hold_timer += delta
				if _attack_hold_timer >= HEAVY_HOLD_THRESHOLD and _attack_cooldown_timer <= 0.0:
					if heavy_attack(cast_origin, _facing_dir):
						_attack_hold_timer = -999.0
		else:
			_attack_hold_timer = 0.0
	else:
		_attack_hold_timer = 0.0

	_sync_visual_facing()
	_update_visual(delta)


func camera_relative_dir(axis: Vector2) -> Vector3:
	if axis.length_squared() < 0.0001:
		return Vector3.ZERO
	var yaw: float = deg_to_rad(camera_yaw_deg)
	var cam_right: Vector3 = Vector3(cos(yaw), 0.0, -sin(yaw)).normalized()
	var cam_forward: Vector3 = Vector3(-sin(yaw), 0.0, -cos(yaw)).normalized()
	var world_dir: Vector3 = cam_right * axis.x + cam_forward * (-axis.y)
	if world_dir.length() > 1.0:
		world_dir = world_dir.normalized()
	return world_dir


func _tick_timers(delta: float) -> void:
	_dodge_timer = maxf(0.0, _dodge_timer - delta)
	_dodge_cooldown_timer = maxf(0.0, _dodge_cooldown_timer - delta)
	_invuln_timer = maxf(0.0, _invuln_timer - delta)
	_parry_timer = maxf(0.0, _parry_timer - delta)
	_stagger_timer = maxf(0.0, _stagger_timer - delta)
	_attack_cooldown_timer = maxf(0.0, _attack_cooldown_timer - delta)
	_stamina_regen_delay_timer = maxf(0.0, _stamina_regen_delay_timer - delta)
	if _combo_reset_timer > 0.0:
		_combo_reset_timer = maxf(0.0, _combo_reset_timer - delta)
		if _combo_reset_timer <= 0.0:
			_combo_step = 0


func _regenerate_resources(delta: float) -> void:
	_regenerate_health(delta)
	var max_stam: float = profile.get_effective_max_stamina()
	if _stamina_regen_delay_timer <= 0.0 and profile.stamina < max_stam:
		profile.stamina = minf(max_stam, profile.stamina + STAMINA_REGEN_RATE * delta)
	var max_mp: float = profile.get_effective_max_mana()
	if profile.mana < max_mp:
		profile.mana = minf(max_mp, profile.mana + MANA_REGEN_RATE * delta)


func _regenerate_health(delta: float) -> void:
	if profile == null or is_downed() or profile.hp <= 0.0 or delta <= 0.0:
		return
	var max_hp: float = profile.get_effective_max_hp()
	if profile.hp >= max_hp:
		return
	var regen_rate: float = get_effective_health_regen()
	if regen_rate > 0.0:
		profile.hp = minf(max_hp, profile.hp + regen_rate * delta)


func get_effective_health_regen() -> float:
	if profile == null:
		return 0.0
	var standing_still: bool = Vector2(velocity.x, velocity.z).length_squared() < 0.04
	return CombatResolver.compute_effective_regen(profile, standing_still)


func _apply_gravity_and_slide(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif velocity.y < 0.0:
		velocity.y = -0.1
	move_and_slide()
	if is_on_floor() and global_position.y >= -1.5:
		_last_safe_pos = global_position
	elif global_position.y < -12.0:
		velocity = Vector3.ZERO
		global_position = _last_safe_pos + Vector3(0.0, 0.35, 0.0)


func _play_ability_cast_feedback(slot_idx: int) -> void:
	var runner: Node = get_node_or_null("AbilityRunner")
	if runner != null and runner.has_method("can_cast_ability"):
		var check: Dictionary = runner.call("can_cast_ability", slot_idx) as Dictionary
		if not bool(check.get("ok", false)):
			return
	if visual != null:
		visual.play_attack(3)
	EventBus.sfx_requested.emit("ability_cast", global_position)


func _perform_basic_attack(origin: Vector3) -> void:
	var weapon_def: CombatTypes.WeaponDef = CombatTypes.get_weapon(profile.weapon_id)
	_attack_cooldown_timer = CombatResolver.compute_weapon_attack_cooldown(
		weapon_def,
		profile.get_attribute("attack_speed"),
		false
	)
	_combo_step = (_combo_step % 3) + 1
	_combo_reset_timer = COMBO_RESET_TIME
	if visual != null:
		visual.play_attack(_combo_step)
	var atk_sfx: String = "sword_swing"
	if weapon_def != null:
		if weapon_def.combat_category == Terms.CombatCategory.RANGED:
			atk_sfx = "bow_shoot"
		elif weapon_def.combat_category == Terms.CombatCategory.MAGIC:
			atk_sfx = "magic_cast"
			var vfx_p: Node = _get_vfx_parent()
			if vfx_p != null:
				CombatVFX.spawn_hit_spark(vfx_p, origin + _facing_dir * 0.65, weapon_def.accent_color, false)
	EventBus.sfx_requested.emit(atk_sfx, global_position)
	basic_attack_triggered.emit(self, weapon_def, _combo_step, origin, _facing_dir)


func heavy_attack(origin: Vector3 = Vector3.INF, facing: Vector3 = Vector3.ZERO) -> bool:
	if profile == null or is_downed():
		return false
	if _dodge_timer > 0.0 or _stagger_timer > 0.0 or _attack_cooldown_timer > 0.0:
		return false

	var weapon_def: CombatTypes.WeaponDef = CombatTypes.get_weapon(profile.weapon_id)
	if weapon_def == null:
		weapon_def = CombatTypes.get_weapon("oak_sword")
	var stam_cost: float = weapon_def.heavy_stamina_cost if weapon_def != null else 20.0
	if profile.stamina < stam_cost:
		return false

	profile.stamina = maxf(0.0, profile.stamina - stam_cost)
	_stamina_regen_delay_timer = STAMINA_REGEN_DELAY
	_attack_cooldown_timer = CombatResolver.compute_weapon_attack_cooldown(
		weapon_def,
		profile.get_attribute("attack_speed"),
		true
	)
	_combo_step = 0
	_combo_reset_timer = 0.0

	var resolved_origin: Vector3 = origin if origin != Vector3.INF else (global_position + Vector3(0.0, 0.7, 0.0))
	var flat_facing: Vector3 = Vector3(facing.x, 0.0, facing.z) if facing != Vector3.ZERO else Vector3(_facing_dir.x, 0.0, _facing_dir.z)
	if flat_facing.length_squared() < 0.001:
		flat_facing = Vector3.FORWARD
	else:
		flat_facing = flat_facing.normalized()
	_facing_dir = flat_facing

	if visual != null:
		visual.play_heavy_attack()
	var heavy_sfx: String = "heavy_swing"
	if weapon_def != null:
		if weapon_def.combat_category == Terms.CombatCategory.RANGED:
			heavy_sfx = "bow_shoot"
		elif weapon_def.combat_category == Terms.CombatCategory.MAGIC:
			heavy_sfx = "magic_cast"
	EventBus.sfx_requested.emit(heavy_sfx, global_position)
	heavy_attack_triggered.emit(self, weapon_def, resolved_origin, flat_facing)

	_resolve_heavy_attack_hit(weapon_def, resolved_origin, flat_facing)
	return true


func _resolve_heavy_attack_hit(
	weapon_def: CombatTypes.WeaponDef,
	origin: Vector3,
	flat_facing: Vector3
) -> void:
	var stats: Dictionary = get_combat_stats()
	var packet: CombatTypes.DamagePacket = CombatResolver.build_weapon_damage_packet(
		weapon_def,
		player_id,
		stats,
		true,
		3,
		profile.is_in_pvp_arena
	)
	packet.knockback = flat_facing * HEAVY_KNOCKBACK_SPEED
	packet.hit_position = origin + flat_facing * 1.1

	var vfx_parent: Node = _get_vfx_parent()
	if weapon_def.combat_category == Terms.CombatCategory.MELEE:
		var reach: float = maxf(2.0, weapon_def.attack_range)
		var melee_hitbox: Hitbox = get_node_or_null("MeleeHitbox") as Hitbox
		if melee_hitbox != null:
			melee_hitbox.configure_sphere(reach * 0.72, flat_facing * (reach * 0.60) + Vector3(0.0, 0.75, 0.0))
			melee_hitbox.activate(packet, 0.20, stats, self, HEAVY_KNOCKBACK_SPEED)
		else:
			_apply_direct_heavy_arc(origin, flat_facing, reach + 0.4, packet, stats)
		if vfx_parent != null:
			CombatVFX.spawn_heavy_strike(vfx_parent, global_position, flat_facing, weapon_def.accent_color, reach)
	else:
		var style: String = "arrow" if weapon_def.combat_category == Terms.CombatCategory.RANGED else "wind_bolt"
		var speed: float = 19.0 if style == "arrow" else 16.0
		if vfx_parent != null:
			var proj: CombatProjectile = CombatProjectile.new()
			vfx_parent.add_child(proj)
			proj.setup(
				style,
				origin + flat_facing * 0.75 + Vector3(0.0, 0.15, 0.0),
				flat_facing,
				speed,
				packet,
				stats,
				self,
				weapon_def.attack_range + 3.0,
				1
			)


func _apply_direct_heavy_arc(
	_origin: Vector3,
	flat_facing: Vector3,
	reach: float,
	packet: CombatTypes.DamagePacket,
	stats: Dictionary
) -> void:
	if not is_inside_tree():
		return
	var seen_ids: Array[int] = []
	for node: Node in get_tree().get_nodes_in_group("combat_hurtbox"):
		if not (node is Hurtbox) or not is_instance_valid(node) or node.is_queued_for_deletion():
			continue
		var hb: Hurtbox = node as Hurtbox
		var target_actor: Node3D = hb.get_owner_actor()
		if target_actor == null or target_actor == self or not is_instance_valid(target_actor):
			continue
		var tid: int = CombatResolver.get_actor_id(target_actor)
		if tid in seen_ids:
			continue
		var t_pos: Vector3 = target_actor.global_position if target_actor.is_inside_tree() else target_actor.position
		var offset: Vector3 = t_pos - global_position
		offset.y = 0.0
		var dist: float = offset.length()
		if dist > reach:
			continue
		if dist > 1.1 and offset.normalized().dot(flat_facing) < -0.1:
			continue
		seen_ids.append(tid)
		var per_pkt: CombatTypes.DamagePacket = CombatResolver.build_weapon_damage_packet(
			CombatTypes.get_weapon(profile.weapon_id),
			player_id,
			stats,
			true,
			3,
			profile.is_in_pvp_arena
		)
		per_pkt.knockback = (offset.normalized() if dist > 0.05 else flat_facing) * HEAVY_KNOCKBACK_SPEED
		per_pkt.hit_position = t_pos + Vector3(0.0, 0.8, 0.0)
		per_pkt.status_effects = packet.status_effects.duplicate()
		hb.receive_hit(per_pkt, stats, self)


func set_weapon(weapon_id: String) -> void:
	if profile != null:
		profile.weapon_id = weapon_id
		if not weapon_id.is_empty() and not (weapon_id in profile.carried_weapons):
			profile.carried_weapons.append(weapon_id)
	if visual != null:
		visual.set_weapon(weapon_id)
	weapon_changed.emit(self, weapon_id)


func _get_vfx_parent() -> Node:
	if is_inside_tree():
		if get_tree().current_scene != null:
			return get_tree().current_scene
		return get_tree().root
	return get_parent()


func _use_healing_potion() -> void:
	if profile.potion_charges <= 0 or is_downed():
		return
	profile.potion_charges -= 1
	var effective_max: float = profile.get_effective_max_hp()
	var heal_amount: float = effective_max * POTION_HEAL_FRACTION
	var actual_heal: float = minf(heal_amount, maxf(0.0, effective_max - profile.hp))
	profile.hp = minf(effective_max, profile.hp + heal_amount)
	EventBus.healing_applied.emit(actor_id, actual_heal if actual_heal > 0.0 else heal_amount, player_id, global_position + Vector3(0.0, 1.1, 0.0))
	var vfx_p: Node = _get_vfx_parent()
	if vfx_p != null:
		CombatVFX.spawn_healing_bloom(vfx_p, global_position, 1.35)
	EventBus.sfx_requested.emit("potion", global_position)


func _drop_item() -> void:
	_drop_counter += 1
	var drop_id: String = "drop_%d_%d" % [player_id, _drop_counter]
	var item_data: Dictionary = {}
	if not profile.inventory.is_empty():
		var popped: Variant = profile.inventory.pop_back()
		if popped is Dictionary:
			item_data = (popped as Dictionary).duplicate(true)
	else:
		var pouch_gold: int = mini(5, profile.gold)
		if pouch_gold > 0:
			profile.gold -= pouch_gold
		item_data = {
			"id": "meadow_herb_pouch",
			"name": "Adventurer's Pouch",
			"type": "material",
			"count": 1,
			"gold": pouch_gold,
		}
	var drop_pos: Vector3 = global_position + _facing_dir * 0.9
	EventBus.item_dropped.emit(drop_id, item_data, drop_pos, player_id)


func _handle_interact(frame: PlayerInputFrame, delta: float) -> void:
	var downed_ally: PlayerCharacter = _find_nearest_downed_teammate()
	if downed_ally != null:
		if frame.interact_held:
			downed_ally.revive_progress = minf(1.0, downed_ally.revive_progress + delta / REVIVE_DURATION)
			downed_ally.revive_progress_changed.emit(downed_ally, downed_ally.revive_progress)
			if downed_ally.revive_progress >= 1.0:
				downed_ally.revive_at_fraction(0.50, player_id)
		else:
			if downed_ally.revive_progress > 0.0:
				downed_ally.revive_progress = maxf(0.0, downed_ally.revive_progress - delta * 0.75)
				downed_ally.revive_progress_changed.emit(downed_ally, downed_ally.revive_progress)
		return

	if frame.interact_just_pressed:
		var nearest_interactable: Node = _find_nearest_interactable()
		if nearest_interactable != null and nearest_interactable.has_method("interact"):
			nearest_interactable.call("interact", self)


func _find_nearest_downed_teammate() -> PlayerCharacter:
	if not is_inside_tree():
		return null
	var best: PlayerCharacter = null
	var best_dist: float = INTERACT_RANGE
	for node: Node in get_tree().get_nodes_in_group("players"):
		if node == self or not (node is PlayerCharacter):
			continue
		var ally: PlayerCharacter = node as PlayerCharacter
		if not ally.is_downed():
			continue
		var dist: float = global_position.distance_to(ally.global_position)
		if dist <= best_dist:
			best_dist = dist
			best = ally
	return best


func _find_nearest_interactable() -> Node:
	if not is_inside_tree():
		return null
	var best: Node = null
	var best_dist: float = INTERACT_RANGE
	for node: Node in get_tree().get_nodes_in_group("interactables"):
		if not (node is Node3D) or not is_instance_valid(node):
			continue
		var node_3d: Node3D = node as Node3D
		if not node_3d.visible:
			continue
		var dist: float = global_position.distance_to(node_3d.global_position)
		if dist <= best_dist:
			best_dist = dist
			best = node
	return best


func revive_at_fraction(hp_fraction: float = 0.50, reviver_id: int = -1) -> void:
	if profile == null:
		return
	profile.is_downed = false
	profile.hp = maxf(1.0, profile.get_effective_max_hp() * clampf(hp_fraction, 0.1, 1.0))
	revive_progress = 0.0
	revive_progress_changed.emit(self, 0.0)
	_invuln_timer = 1.0
	var vfx_p: Node = _get_vfx_parent()
	if vfx_p != null:
		CombatVFX.spawn_healing_bloom(vfx_p, global_position, 1.8)
	EventBus.player_revived.emit(player_id, reviver_id)
	EventBus.sfx_requested.emit("revive", global_position)


func _sync_visual_facing() -> void:
	if visual == null:
		return
	if _facing_dir.length_squared() > 0.001:
		visual.rotation.y = atan2(-_facing_dir.x, -_facing_dir.z)


func _update_visual(delta: float) -> void:
	if visual == null:
		return
	var horiz_speed: float = Vector2(velocity.x, velocity.z).length()
	if _is_sprinting and is_on_floor() and horiz_speed > BASE_WALK_SPEED * 1.1:
		_sprint_puff_timer -= delta
		if _sprint_puff_timer <= 0.0:
			_sprint_puff_timer = 0.18
			var vfx_p: Node = _get_vfx_parent()
			if vfx_p != null and is_inside_tree():
				CombatVFX.spawn_sprint_dust(vfx_p, global_position, _facing_dir)
	else:
		_sprint_puff_timer = 0.04

	visual.update_animation(delta, {
		"speed_ratio": horiz_speed / BASE_WALK_SPEED,
		"is_sprinting": _is_sprinting,
		"is_blocking": _is_blocking,
		"is_downed": is_downed(),
		"is_confused": _is_confused,
		"is_staggered": _stagger_timer > 0.0,
	})


# ---------------------------------------------------------------------------
# Actor Combat Contract
# ---------------------------------------------------------------------------

func get_combat_stats() -> Dictionary:
	if profile == null:
		return {
			"attributes": {},
			"defense": 0.0,
			"evasion": 0.0,
			"crit_chance": 0.05,
			"crit_damage": 0.0,
			"attack_speed": 1.0,
		}
	return {
		"attributes": profile.attributes,
		"defense": profile.get_attribute("defense"),
		"evasion": profile.get_attribute("evasion"),
		"crit_chance": 0.05 + profile.get_attribute("critical_chance") * 0.02,
		"crit_damage": profile.get_attribute("critical_damage") * 0.1,
		"attack_speed": 1.0 + profile.get_attribute("attack_speed") * 0.04,
	}


func is_blocking() -> bool:
	return not is_downed() and _is_blocking


func is_parry_window() -> bool:
	return not is_downed() and _is_blocking and _parry_timer > 0.0


func is_invulnerable() -> bool:
	return _invuln_timer > 0.0


func is_downed() -> bool:
	return profile != null and profile.is_downed


func get_facing_dir() -> Vector3:
	return _facing_dir


func set_facing_dir(dir: Vector3) -> void:
	var flat: Vector3 = Vector3(dir.x, 0.0, dir.z)
	if flat.length_squared() > 0.0001:
		_facing_dir = flat.normalized()
		_sync_visual_facing()


func apply_damage_result(result: CombatTypes.DamageResult, packet: CombatTypes.DamagePacket = null) -> void:
	if profile == null or result == null:
		return
	if result.was_friendly_blocked or result.was_evaded or result.was_parried or is_downed():
		return
	if result.final_amount > 0.0:
		var min_hp: float = 1.0 if profile.is_in_training_grounds else 0.0
		profile.hp = maxf(min_hp, profile.hp - result.final_amount)
		if visual != null:
			visual.play_hurt()
		if profile.hp <= 0.0 and not profile.is_in_training_grounds:
			profile.hp = 0.0
			profile.is_downed = true
			revive_progress = 0.0
			result.target_downed = true
			EventBus.player_downed.emit(player_id)
			if CoopSession.all_players_downed():
				EventBus.party_wiped.emit(WorldState.get_respawn_position())
		elif packet != null:
			ElementalInteractions.on_damage_received(self, packet, result)


func apply_heal(amount: float, _source_player_id: int = -1) -> void:
	if profile == null or amount <= 0.0 or is_downed():
		return
	var max_hp: float = profile.get_effective_max_hp()
	profile.hp = minf(max_hp, profile.hp + amount)


func apply_stagger(duration: float) -> void:
	_stagger_timer = maxf(_stagger_timer, duration)


func apply_knockback(impulse: Vector3) -> void:
	_knockback_velocity += Vector3(impulse.x, 0.0, impulse.z)


func set_speed_multiplier(mult: float) -> void:
	_speed_multiplier = clampf(mult, 0.15, 2.5)


func set_confused(confused: bool) -> void:
	_is_confused = confused


func is_confused() -> bool:
	return _is_confused
