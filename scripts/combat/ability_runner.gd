class_name AbilityRunner
extends Node
## Manages Active Ability cooldowns, Weapon-Ability Compatibility, resource costs,
## Ability execution across all 10 Active Abilities (with linear Ability Level
## scaling and Final Form enhancements), Passive Ability integration,
## Solo & Cooperative Ability Synergies, and Weapon + Ability elemental interactions.

signal ability_cast(player_id: int, ability_id: String, slot_idx: int)
signal ability_failed(player_id: int, ability_id: String, reason: String)

const COOP_SYNERGY_WINDOW_SEC: float = 2.5
const COOP_SYNERGY_RADIUS_M: float = 6.5

static var _recent_ability_fields: Array[Dictionary] = []
static var _test_clock_offset_sec: float = 0.0

var player_id: int = 0
var owner_actor: Node3D = null
var _cooldowns: Dictionary = {}


func _ready() -> void:
	if owner_actor == null and get_parent() is Node3D:
		owner_actor = get_parent() as Node3D
		var raw_id: Variant = owner_actor.get("actor_id")
		if raw_id != null:
			player_id = int(raw_id)


func setup(p_player_id: int, p_owner_actor: Node3D) -> void:
	player_id = p_player_id
	owner_actor = p_owner_actor
	_connect_owner_weapon_signals(owner_actor)


func _connect_owner_weapon_signals(actor: Node3D) -> void:
	if actor == null:
		return
	if actor.has_signal("basic_attack_triggered"):
		var cb_basic: Callable = Callable(self, "_on_owner_basic_attack")
		if not actor.is_connected("basic_attack_triggered", cb_basic):
			actor.connect("basic_attack_triggered", cb_basic)
	if actor.has_signal("heavy_attack_triggered"):
		var cb_heavy: Callable = Callable(self, "_on_owner_heavy_attack")
		if not actor.is_connected("heavy_attack_triggered", cb_heavy):
			actor.connect("heavy_attack_triggered", cb_heavy)


func _on_owner_basic_attack(
	_player_node: Node3D,
	weapon_def: CombatTypes.WeaponDef,
	_combo_step: int,
	origin: Vector3,
	facing: Vector3
) -> void:
	_trigger_weapon_field_interaction(weapon_def, origin, facing)


func _on_owner_heavy_attack(
	_player_node: Node3D,
	weapon_def: CombatTypes.WeaponDef,
	origin: Vector3,
	facing: Vector3
) -> void:
	_trigger_weapon_field_interaction(weapon_def, origin, facing)


func _trigger_weapon_field_interaction(
	weapon_def: CombatTypes.WeaponDef,
	origin: Vector3,
	facing: Vector3
) -> void:
	if weapon_def == null:
		return
	var flat_facing: Vector3 = Vector3(facing.x, 0.0, facing.z)
	if flat_facing.length_squared() > 0.001:
		flat_facing = flat_facing.normalized()
	else:
		flat_facing = Vector3.FORWARD
	var reach_pos: Vector3 = _resolve_origin(origin) + flat_facing * minf(maxf(1.2, weapon_def.attack_range * 0.5), 2.4)
	check_weapon_elemental_interaction(weapon_def.id, reach_pos, player_id)


func _process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	var finished_ids: Array[String] = []
	for key: Variant in _cooldowns.keys():
		var ab_id: String = str(key)
		var rem: float = float(_cooldowns[ab_id]) - delta
		if rem <= 0.0:
			finished_ids.append(ab_id)
		else:
			_cooldowns[ab_id] = rem
	for ab_id: String in finished_ids:
		_cooldowns.erase(ab_id)


func get_cooldown_remaining(ability_id: String) -> float:
	return maxf(0.0, float(_cooldowns.get(ability_id, 0.0)))


func is_on_cooldown(ability_id: String) -> bool:
	return get_cooldown_remaining(ability_id) > 0.0


static func clear_synergy_registry() -> void:
	_recent_ability_fields.clear()
	_test_clock_offset_sec = 0.0


static func advance_synergy_clock_for_test(seconds: float) -> void:
	_test_clock_offset_sec += seconds


static func get_recent_ability_fields_count() -> int:
	_prune_expired_fields()
	return _recent_ability_fields.size()


static func _now_seconds() -> float:
	return float(Time.get_ticks_msec()) * 0.001 + _test_clock_offset_sec


static func _prune_expired_fields() -> void:
	var now: float = _now_seconds()
	var i: int = _recent_ability_fields.size() - 1
	while i >= 0:
		var entry: Dictionary = _recent_ability_fields[i]
		if now - float(entry.get("time", 0.0)) > COOP_SYNERGY_WINDOW_SEC:
			_recent_ability_fields.remove_at(i)
		i -= 1


func _get_autoload(autoload_name: String) -> Node:
	if is_inside_tree():
		return get_tree().root.get_node_or_null(autoload_name)
	var main_loop: MainLoop = Engine.get_main_loop()
	if main_loop is SceneTree:
		return (main_loop as SceneTree).root.get_node_or_null(autoload_name)
	return null


func _get_profile() -> RefCounted:
	var coop: Node = _get_autoload("CoopSession")
	if coop == null:
		return null
	return coop.call("get_player", player_id) as RefCounted


func can_cast_ability(slot_idx: int) -> Dictionary:
	var profile: RefCounted = _get_profile()
	if profile == null:
		return { "ok": false, "reason": "no_profile", "ability": null }
	if bool(profile.get("is_downed")) or (owner_actor != null and owner_actor.has_method("is_downed") and bool(owner_actor.call("is_downed"))):
		return { "ok": false, "reason": "downed", "ability": null }
	var ability_ids: Array[String] = profile.get("active_ability_ids") as Array[String]
	if slot_idx < 0 or slot_idx >= ability_ids.size():
		return { "ok": false, "reason": "empty_slot", "ability": null }

	var ability_id: String = ability_ids[slot_idx]
	return _can_cast_ability_def(profile, ability_id)


func _can_cast_ability_def(profile: RefCounted, ability_id: String) -> Dictionary:
	var ability: CombatTypes.AbilityDef = CombatTypes.get_ability(ability_id)
	if ability == null:
		return { "ok": false, "reason": "unknown_ability", "ability": null }
	var weapon_id: String = str(profile.get("weapon_id"))
	if not CombatTypes.is_weapon_compatible(weapon_id, ability_id):
		return { "ok": false, "reason": "incompatible_weapon", "ability": ability }
	if is_on_cooldown(ability_id):
		return { "ok": false, "reason": "on_cooldown", "ability": ability }
	if float(profile.get("mana")) < ability.mana_cost:
		return { "ok": false, "reason": "insufficient_mana", "ability": ability }
	if float(profile.get("stamina")) < ability.stamina_cost:
		return { "ok": false, "reason": "insufficient_stamina", "ability": ability }
	return { "ok": true, "reason": "", "ability": ability }


func trigger_ability(
	slot_idx: int,
	origin: Vector3 = Vector3.INF,
	facing: Vector3 = Vector3.ZERO
) -> bool:
	var profile: RefCounted = _get_profile()
	var check: Dictionary = can_cast_ability(slot_idx)
	var ability: CombatTypes.AbilityDef = check.get("ability", null) as CombatTypes.AbilityDef
	if not bool(check.get("ok", false)) or ability == null or profile == null:
		var failed_id: String = ability.id if ability != null else ""
		ability_failed.emit(player_id, failed_id, str(check.get("reason", "failed")))
		return false

	profile.set("mana", maxf(0.0, float(profile.get("mana")) - ability.mana_cost))
	profile.set("stamina", maxf(0.0, float(profile.get("stamina")) - ability.stamina_cost))
	_apply_overflowing_font_cdr(profile, ability.id)
	_cooldowns[ability.id] = ability.cooldown

	var cast_origin: Vector3 = _resolve_origin(origin)
	var cast_facing: Vector3 = _resolve_facing(facing)
	_execute_ability(ability, profile, cast_origin, cast_facing)
	ability_cast.emit(player_id, ability.id, slot_idx)
	_register_and_check_coop_synergy(ability, cast_origin)
	return true


func trigger_synergy(
	origin: Vector3 = Vector3.INF,
	facing: Vector3 = Vector3.ZERO
) -> bool:
	var profile: RefCounted = _get_profile()
	if profile == null:
		ability_failed.emit(player_id, "", "no_profile")
		return false
	if bool(profile.get("is_downed")) or (owner_actor != null and owner_actor.has_method("is_downed") and bool(owner_actor.call("is_downed"))):
		ability_failed.emit(player_id, "", "downed")
		return false
	var ability_ids: Array[String] = profile.get("active_ability_ids") as Array[String]
	if ability_ids.size() < 2:
		ability_failed.emit(player_id, "", "need_two_abilities")
		return false

	var ab_a_id: String = ability_ids[0]
	var ab_b_id: String = ability_ids[1]
	var synergy: CombatTypes.SynergyDef = CombatTypes.find_synergy(ab_a_id, ab_b_id, false)
	if synergy == null:
		ability_failed.emit(player_id, "", "no_solo_synergy")
		return false

	var ab_a: CombatTypes.AbilityDef = CombatTypes.get_ability(ab_a_id)
	var ab_b: CombatTypes.AbilityDef = CombatTypes.get_ability(ab_b_id)
	if ab_a == null or ab_b == null:
		return false
	var weapon_id: String = str(profile.get("weapon_id"))
	if not CombatTypes.is_weapon_compatible(weapon_id, ab_a_id) or not CombatTypes.is_weapon_compatible(weapon_id, ab_b_id):
		ability_failed.emit(player_id, synergy.id, "incompatible_weapon")
		return false
	if is_on_cooldown(ab_a_id) or is_on_cooldown(ab_b_id):
		ability_failed.emit(player_id, synergy.id, "on_cooldown")
		return false

	var total_mana: float = ab_a.mana_cost + ab_b.mana_cost
	var total_stamina: float = ab_a.stamina_cost + ab_b.stamina_cost
	if float(profile.get("mana")) < total_mana or float(profile.get("stamina")) < total_stamina:
		ability_failed.emit(player_id, synergy.id, "insufficient_resources")
		return false

	profile.set("mana", maxf(0.0, float(profile.get("mana")) - total_mana))
	profile.set("stamina", maxf(0.0, float(profile.get("stamina")) - total_stamina))
	_cooldowns[ab_a_id] = ab_a.cooldown
	_cooldowns[ab_b_id] = ab_b.cooldown

	var cast_origin: Vector3 = _resolve_origin(origin)
	var cast_facing: Vector3 = _resolve_facing(facing)
	var level_mult: float = 0.5 * (
		AbilityRollSystem.get_ability_power_multiplier(profile, ab_a_id)
		+ AbilityRollSystem.get_ability_power_multiplier(profile, ab_b_id)
	)
	_execute_synergy_burst(synergy, [player_id], cast_origin, cast_facing, level_mult)
	return true


func check_weapon_elemental_interaction(
	weapon_id: String,
	hit_position: Vector3,
	attacker_id_override: int = -1
) -> CombatTypes.ElementalReactionDef:
	_prune_expired_fields()
	var weapon: CombatTypes.WeaponDef = CombatTypes.get_weapon(weapon_id)
	if weapon == null or weapon.damage_type == Terms.DamageType.PHYSICAL:
		return null

	var matched_idx: int = -1
	var matched_reaction: CombatTypes.ElementalReactionDef = null
	for i: int in range(_recent_ability_fields.size()):
		var entry: Dictionary = _recent_ability_fields[i]
		if bool(entry.get("weapon_reacted", false)):
			continue
		var field_pos: Vector3 = entry.get("position", Vector3.ZERO) as Vector3
		var field_radius: float = maxf(COOP_SYNERGY_RADIUS_M, float(entry.get("radius", COOP_SYNERGY_RADIUS_M)))
		if hit_position.distance_to(field_pos) > field_radius:
			continue
		var field_elem: Terms.DamageType = int(entry.get("damage_type", int(Terms.DamageType.PHYSICAL))) as Terms.DamageType
		if field_elem == Terms.DamageType.PHYSICAL:
			continue
		var reaction: CombatTypes.ElementalReactionDef = CombatTypes.find_elemental_reaction(weapon.damage_type, field_elem)
		if reaction != null:
			matched_idx = i
			matched_reaction = reaction
			break

	if matched_reaction == null or matched_idx < 0:
		return null

	_recent_ability_fields[matched_idx]["weapon_reacted"] = true

	var profile: RefCounted = _get_profile()
	var attacker_stats: Dictionary = _build_stats(profile)
	var src_pid: int = attacker_id_override if attacker_id_override >= 0 else player_id

	var pkt: CombatTypes.DamagePacket = CombatTypes.DamagePacket.new()
	pkt.attacker_id = src_pid
	pkt.attacker_team = Terms.Team.PLAYERS
	pkt.combat_category = weapon.combat_category
	pkt.damage_type = matched_reaction.damage_type
	pkt.base_amount = matched_reaction.bonus_damage
	pkt.crit_chance = CombatResolver.compute_crit_chance(pkt, attacker_stats)
	pkt.crit_multiplier = CombatResolver.compute_crit_multiplier(pkt, attacker_stats)
	pkt.source_ability_id = matched_reaction.id
	pkt.hit_position = hit_position
	if matched_reaction.applies_status:
		pkt.status_effects.append(
			CombatTypes.StatusInstance.new(
				matched_reaction.status_type,
				matched_reaction.status_duration,
				matched_reaction.status_magnitude,
				src_pid
			)
		)

	_apply_aoe_damage(hit_position, matched_reaction.radius, pkt, attacker_stats)
	CombatVFX.spawn_hit_spark(_get_vfx_parent(), hit_position + Vector3(0.0, 0.6, 0.0), matched_reaction.accent_color, true)

	var event_bus: Node = _get_autoload("EventBus")
	if event_bus != null:
		event_bus.emit_signal("elemental_reaction_triggered", matched_reaction, hit_position, src_pid)
		event_bus.emit_signal("sfx_requested", "synergy", hit_position)
	return matched_reaction


func _execute_ability(
	ability: CombatTypes.AbilityDef,
	profile: RefCounted,
	origin: Vector3,
	facing: Vector3
) -> void:
	var attacker_stats: Dictionary = _build_stats(profile)
	var vfx_parent: Node = _get_vfx_parent()
	var event_bus: Node = _get_autoload("EventBus")
	var is_final: bool = AbilityRollSystem.is_final_form(profile, ability.id)

	match ability.id:
		"flame_arc":
			var eff_radius: float = ability.radius * (1.25 if is_final else 1.0)
			CombatVFX.spawn_fire_wave(vfx_parent, origin, facing, eff_radius)
			if event_bus != null:
				event_bus.emit_signal("sfx_requested", "sword_swing", origin)
			var packet: CombatTypes.DamagePacket = _make_ability_packet(ability, profile, origin)
			_apply_aoe_damage(origin, eff_radius, packet, attacker_stats, facing, 0.05)
			if is_final:
				var scorch_pkt: CombatTypes.DamagePacket = _make_ability_packet(ability, profile, origin)
				scorch_pkt.base_amount *= 0.35
				CombatVFX.spawn_fire_wave(vfx_parent, origin + facing * 0.6, facing, eff_radius * 0.9)
				_apply_aoe_damage(origin, eff_radius, scorch_pkt, attacker_stats, facing, 0.05)

		"whirl_dash":
			var eff_radius: float = ability.radius * (1.3 if is_final else 1.0)
			CombatVFX.spawn_wind_vortex(vfx_parent, origin, eff_radius)
			if event_bus != null:
				event_bus.emit_signal("sfx_requested", "dodge", origin)
			if owner_actor != null and owner_actor.has_method("apply_knockback"):
				owner_actor.call("apply_knockback", facing * 9.5)
			var packet: CombatTypes.DamagePacket = _make_ability_packet(ability, profile, origin)
			if is_final:
				packet.status_effects.append(
					CombatTypes.StatusInstance.new(Terms.StatusEffectType.SLOW, 2.5, 0.35, player_id)
				)
				_pull_enemies_inward(origin, eff_radius, 5.5)
			_apply_aoe_damage(origin, eff_radius, packet, attacker_stats)

		"gale_gust":
			CombatVFX.spawn_wind_vortex(vfx_parent, origin + facing * 0.8, 1.8)
			if event_bus != null:
				event_bus.emit_signal("sfx_requested", "magic_cast", origin)
			var packet: CombatTypes.DamagePacket = _make_ability_packet(ability, profile, origin)
			packet.status_effects.append(
				CombatTypes.StatusInstance.new(Terms.StatusEffectType.SLOW, 2.5, 0.45, player_id)
			)
			var pierce: int = 2 if is_final else 0
			_spawn_projectile("wind_bolt", origin + Vector3(0.0, 0.85, 0.0) + facing * 0.8, facing, 14.0, packet, attacker_stats, ability.range_distance, pierce)
			if is_final:
				for angle_offset: float in [-0.24, 0.24]:
					var side_dir: Vector3 = facing.rotated(Vector3.UP, angle_offset)
					var side_pkt: CombatTypes.DamagePacket = _make_ability_packet(ability, profile, origin)
					side_pkt.base_amount *= 0.65
					side_pkt.status_effects.append(
						CombatTypes.StatusInstance.new(Terms.StatusEffectType.SLOW, 2.5, 0.45, player_id)
					)
					_spawn_projectile("wind_bolt", origin + Vector3(0.0, 0.85, 0.0) + side_dir * 0.8, side_dir, 14.0, side_pkt, attacker_stats, ability.range_distance, 1)

		"frost_lance":
			if event_bus != null:
				event_bus.emit_signal("sfx_requested", "magic_cast", origin)
			var packet: CombatTypes.DamagePacket = _make_ability_packet(ability, profile, origin)
			if ability.applies_status:
				var slow_mag: float = 0.50 if is_final else ability.status_magnitude
				packet.status_effects.append(
					CombatTypes.StatusInstance.new(ability.status_type, ability.status_duration, slow_mag, player_id)
				)
			var pierce: int = 3 if is_final else 0
			_spawn_projectile("frost_lance", origin + Vector3(0.0, 0.85, 0.0) + facing * 0.8, facing, 16.0, packet, attacker_stats, ability.range_distance, pierce)
			if is_final:
				CombatVFX.spawn_hit_spark(vfx_parent, origin + facing * 1.4 + Vector3(0.0, 0.6, 0.0), ability.accent_color, true)

		"mending_bloom":
			var eff_radius: float = ability.radius * (1.35 if is_final else 1.0)
			CombatVFX.spawn_healing_bloom(vfx_parent, origin, eff_radius)
			if event_bus != null:
				event_bus.emit_signal("sfx_requested", "potion", origin)
			_apply_mending_bloom(ability, profile, origin, eff_radius, is_final)

		"stone_slam":
			var eff_radius: float = ability.radius * (1.35 if is_final else 1.0)
			CombatVFX.spawn_slash_arc(vfx_parent, origin, facing, ability.accent_color, eff_radius)
			if event_bus != null:
				event_bus.emit_signal("sfx_requested", "sword_swing", origin)
				event_bus.emit_signal("camera_shake_requested", 0.22 if is_final else 0.14, 0.18)
			var packet: CombatTypes.DamagePacket = _make_ability_packet(ability, profile, origin)
			if ability.applies_status:
				packet.status_effects.append(
					CombatTypes.StatusInstance.new(ability.status_type, ability.status_duration, ability.status_magnitude, player_id)
				)
			var hit_actors: Array[Node3D] = _apply_aoe_damage(origin, eff_radius, packet, attacker_stats)
			if is_final:
				for hit_actor: Node3D in hit_actors:
					if hit_actor.has_method("apply_stagger"):
						hit_actor.call("apply_stagger", 1.1)

		"piercing_volley":
			if event_bus != null:
				event_bus.emit_signal("sfx_requested", "bow_shoot", origin)
			var angles: Array[float] = [-0.22, 0.0, 0.22]
			if is_final:
				angles = [-0.34, -0.17, 0.0, 0.17, 0.34]
			var bonus_crit: float = 0.20 if is_final else 0.0
			for angle_offset: float in angles:
				var arrow_dir: Vector3 = facing.rotated(Vector3.UP, angle_offset)
				var packet: CombatTypes.DamagePacket = _make_ability_packet(ability, profile, origin)
				packet.crit_chance = clampf(packet.crit_chance + bonus_crit, 0.0, CombatResolver.MAX_CRIT_CHANCE)
				_spawn_projectile("arrow", origin + Vector3(0.0, 0.85, 0.0) + arrow_dir * 0.7, arrow_dir, 18.0, packet, attacker_stats, ability.range_distance, 1)

		"spark_bolt":
			if event_bus != null:
				event_bus.emit_signal("sfx_requested", "magic_cast", origin)
			var packet: CombatTypes.DamagePacket = _make_ability_packet(ability, profile, origin)
			_spawn_projectile("spark_bolt", origin + Vector3(0.0, 0.85, 0.0) + facing * 0.8, facing, 19.0, packet, attacker_stats, ability.range_distance, 0)
			if is_final:
				_execute_spark_chain_arc(ability, profile, origin, attacker_stats, 3)

		"tidal_wave":
			var eff_radius: float = ability.radius * (1.35 if is_final else 1.0)
			CombatVFX.spawn_wind_vortex(vfx_parent, origin + facing * 1.1, eff_radius)
			CombatVFX.spawn_slash_arc(vfx_parent, origin, facing, ability.accent_color, eff_radius)
			if event_bus != null:
				event_bus.emit_signal("sfx_requested", "potion", origin)
			var packet: CombatTypes.DamagePacket = _make_ability_packet(ability, profile, origin)
			var slow_mag: float = 0.45 if is_final else ability.status_magnitude
			if ability.applies_status:
				packet.status_effects.append(
					CombatTypes.StatusInstance.new(ability.status_type, ability.status_duration, slow_mag, player_id)
				)
			_apply_aoe_damage(origin, eff_radius, packet, attacker_stats, facing, -0.15, 9.0)

		"shadow_lunge":
			CombatVFX.spawn_slash_arc(vfx_parent, origin, facing, ability.accent_color, ability.radius * 1.15)
			if event_bus != null:
				event_bus.emit_signal("sfx_requested", "dodge", origin)
			if owner_actor != null and owner_actor.has_method("apply_knockback"):
				owner_actor.call("apply_knockback", facing * 8.0)
			var lunge_center: Vector3 = origin + facing * 1.2
			var eff_radius: float = ability.radius * (1.2 if is_final else 1.0)
			_apply_shadow_lunge_damage(ability, profile, lunge_center, eff_radius, attacker_stats, is_final)

		_:
			CombatVFX.spawn_slash_arc(vfx_parent, origin, facing, ability.accent_color, ability.radius)
			var fallback_pkt: CombatTypes.DamagePacket = _make_ability_packet(ability, profile, origin)
			_apply_aoe_damage(origin, ability.radius, fallback_pkt, attacker_stats)

	_apply_hearthfire_splash_if_active(ability, profile, origin, attacker_stats)


func _execute_spark_chain_arc(
	ability: CombatTypes.AbilityDef,
	profile: RefCounted,
	origin: Vector3,
	attacker_stats: Dictionary,
	max_targets: int
) -> void:
	var chained: int = 0
	var vfx_parent: Node = _get_vfx_parent()
	for hurtbox: Hurtbox in _find_hurtboxes_in_radius(origin, ability.range_distance):
		if chained >= max_targets:
			break
		var target_actor: Node3D = hurtbox.get_owner_actor()
		if target_actor == null or (owner_actor != null and target_actor == owner_actor):
			continue
		if CombatResolver.get_actor_team(target_actor) == Terms.Team.PLAYERS:
			continue
		var target_pos: Vector3 = target_actor.global_position if target_actor.is_inside_tree() else target_actor.position
		var arc_pkt: CombatTypes.DamagePacket = _make_ability_packet(ability, profile, target_pos)
		arc_pkt.base_amount *= 0.65
		hurtbox.receive_hit(arc_pkt, attacker_stats, owner_actor)
		CombatVFX.spawn_hit_spark(vfx_parent, target_pos + Vector3(0.0, 0.85, 0.0), ability.accent_color, true)
		chained += 1


func _apply_shadow_lunge_damage(
	ability: CombatTypes.AbilityDef,
	profile: RefCounted,
	center: Vector3,
	radius: float,
	attacker_stats: Dictionary,
	is_final: bool
) -> void:
	for hurtbox: Hurtbox in _find_hurtboxes_in_radius(center, radius):
		var target_actor: Node3D = hurtbox.get_owner_actor()
		if target_actor == null or (owner_actor != null and target_actor == owner_actor):
			continue
		var target_pos: Vector3 = target_actor.global_position if target_actor.is_inside_tree() else target_actor.position
		var pkt: CombatTypes.DamagePacket = _make_ability_packet(ability, profile, target_pos)
		var poison_mag: float = ability.status_magnitude * (1.5 if is_final else 1.0)
		if ability.applies_status:
			pkt.status_effects.append(
				CombatTypes.StatusInstance.new(ability.status_type, ability.status_duration, poison_mag, player_id)
			)
		if is_final:
			var sc: StatusComponent = _find_status_component(target_actor)
			if sc != null and sc.has_status(Terms.StatusEffectType.POISON):
				pkt.crit_chance = 1.0
		hurtbox.receive_hit(pkt, attacker_stats, owner_actor)


func _apply_hearthfire_splash_if_active(
	ability: CombatTypes.AbilityDef,
	profile: RefCounted,
	origin: Vector3,
	attacker_stats: Dictionary
) -> void:
	if ability.damage_type != Terms.DamageType.FIRE:
		return
	var mods: Dictionary = attacker_stats.get("passive_modifiers", {}) as Dictionary
	var perks: Dictionary = mods.get("perks", {}) as Dictionary
	if not perks.has("hearthfire_aura"):
		return
	var ratio: float = float(perks["hearthfire_aura"])
	var splash_pkt: CombatTypes.DamagePacket = _make_ability_packet(ability, profile, origin)
	splash_pkt.base_amount *= ratio
	_apply_aoe_damage(origin, ability.radius * 1.1, splash_pkt, attacker_stats)


func _apply_overflowing_font_cdr(profile: RefCounted, cast_ability_id: String) -> void:
	if profile == null:
		return
	var mods: Dictionary = PassiveAbilityEngine.evaluate_profile(profile)
	var perks: Dictionary = mods.get("perks", {}) as Dictionary
	if not perks.has("overflowing_font"):
		return
	var cdr: float = float(perks["overflowing_font"])
	for key: Variant in _cooldowns.keys():
		var ab_id: String = str(key)
		if ab_id == cast_ability_id:
			continue
		var rem: float = float(_cooldowns[ab_id]) - cdr
		if rem <= 0.0:
			_cooldowns.erase(ab_id)
		else:
			_cooldowns[ab_id] = rem


func _pull_enemies_inward(center: Vector3, radius: float, strength: float) -> void:
	for hurtbox: Hurtbox in _find_hurtboxes_in_radius(center, radius):
		var target_actor: Node3D = hurtbox.get_owner_actor()
		if target_actor == null or (owner_actor != null and target_actor == owner_actor):
			continue
		if CombatResolver.get_actor_team(target_actor) == Terms.Team.PLAYERS:
			continue
		var target_pos: Vector3 = target_actor.global_position if target_actor.is_inside_tree() else target_actor.position
		var to_center: Vector3 = center - target_pos
		to_center.y = 0.0
		if to_center.length_squared() > 0.01 and target_actor.has_method("apply_knockback"):
			target_actor.call("apply_knockback", to_center.normalized() * strength)


func _register_and_check_coop_synergy(ability: CombatTypes.AbilityDef, origin: Vector3) -> void:
	_prune_expired_fields()
	var now: float = _now_seconds()

	var matched_idx: int = -1
	var matched_synergy: CombatTypes.SynergyDef = null
	for i: int in range(_recent_ability_fields.size()):
		var entry: Dictionary = _recent_ability_fields[i]
		var other_pid: int = int(entry.get("player_id", -1))
		if other_pid == player_id:
			continue
		var other_pos: Vector3 = entry.get("position", Vector3.ZERO) as Vector3
		if origin.distance_to(other_pos) > COOP_SYNERGY_RADIUS_M:
			continue
		var other_ab: String = str(entry.get("ability_id", ""))
		var syn: CombatTypes.SynergyDef = CombatTypes.find_synergy(other_ab, ability.id, true)
		if syn != null:
			matched_idx = i
			matched_synergy = syn
			break

	if matched_synergy != null and matched_idx >= 0:
		var partner_entry: Dictionary = _recent_ability_fields[matched_idx]
		var partner_pid: int = int(partner_entry.get("player_id", -1))
		var partner_pos: Vector3 = partner_entry.get("position", origin) as Vector3
		var partner_mult: float = float(partner_entry.get("power_mult", 1.0))
		_recent_ability_fields.remove_at(matched_idx)

		var profile: RefCounted = _get_profile()
		var my_mult: float = AbilityRollSystem.get_ability_power_multiplier(profile, ability.id)
		var avg_mult: float = 0.5 * (partner_mult + my_mult)

		var center: Vector3 = (origin + partner_pos) * 0.5
		var participants: Array[int] = [partner_pid, player_id]
		_execute_synergy_burst(matched_synergy, participants, center, _resolve_facing(Vector3.ZERO), avg_mult)
		return

	var cast_profile: RefCounted = _get_profile()
	var cast_mult: float = AbilityRollSystem.get_ability_power_multiplier(cast_profile, ability.id)
	_recent_ability_fields.append({
		"ability_id": ability.id,
		"player_id": player_id,
		"position": origin,
		"radius": maxf(COOP_SYNERGY_RADIUS_M, ability.radius),
		"damage_type": int(ability.damage_type),
		"power_mult": cast_mult,
		"weapon_reacted": false,
		"time": now,
	})


func _execute_synergy_burst(
	synergy: CombatTypes.SynergyDef,
	player_ids: Array[int],
	center: Vector3,
	facing: Vector3,
	level_mult: float = 1.0
) -> void:
	var profile: RefCounted = _get_profile()
	var attacker_stats: Dictionary = _build_stats(profile)
	var mods: Dictionary = attacker_stats.get("passive_modifiers", {}) as Dictionary
	var dmg_scale: float = level_mult * (1.0 + float(mods.get("bonus_damage_pct", 0.0)))
	if synergy.is_cooperative:
		dmg_scale *= (1.0 + float(mods.get("bonus_coop_synergy_pct", 0.0)))

	var pkt: CombatTypes.DamagePacket = CombatTypes.DamagePacket.new()
	pkt.attacker_id = player_id
	pkt.attacker_team = Terms.Team.PLAYERS
	pkt.combat_category = synergy.combat_category
	pkt.damage_type = synergy.damage_type
	pkt.base_amount = synergy.bonus_damage * dmg_scale
	pkt.crit_chance = CombatResolver.compute_crit_chance(pkt, attacker_stats)
	pkt.crit_multiplier = CombatResolver.compute_crit_multiplier(pkt, attacker_stats)
	pkt.source_ability_id = synergy.id
	pkt.hit_position = center

	if synergy.id == "rime_squall":
		pkt.status_effects.append(
			CombatTypes.StatusInstance.new(Terms.StatusEffectType.SLOW, 3.5, 0.45, player_id)
		)
	elif synergy.id == "seismic_cinder":
		pkt.status_effects.append(
			CombatTypes.StatusInstance.new(Terms.StatusEffectType.SLOW, 3.0, 0.35, player_id)
		)
	elif synergy.id == "storm_surge":
		pkt.status_effects.append(
			CombatTypes.StatusInstance.new(Terms.StatusEffectType.CONFUSION, 2.0, 1.0, player_id)
		)
	elif synergy.id == "ember_cyclone" and owner_actor != null and owner_actor.has_method("apply_knockback"):
		owner_actor.call("apply_knockback", facing * 6.0)

	var hit_actors: Array[Node3D] = _apply_aoe_damage(center, synergy.radius, pkt, attacker_stats)
	if synergy.id == "seismic_cinder":
		for hit_actor: Node3D in hit_actors:
			if hit_actor.has_method("apply_stagger"):
				hit_actor.call("apply_stagger", 0.9)

	CombatVFX.spawn_synergy_burst(_get_vfx_parent(), center, synergy.id, synergy.radius)

	var event_bus: Node = _get_autoload("EventBus")
	if event_bus != null:
		event_bus.emit_signal("synergy_triggered", synergy, player_ids, center)
		event_bus.emit_signal("camera_shake_requested", 0.24, 0.22)
		event_bus.emit_signal("sfx_requested", "synergy", center)
		if synergy.is_cooperative:
			event_bus.emit_signal("notification_banner", synergy.display_name + "!", "Cooperative Ability Synergy", synergy.accent_color)


func _apply_mending_bloom(
	ability: CombatTypes.AbilityDef,
	profile: RefCounted,
	origin: Vector3,
	eff_radius: float = -1.0,
	is_final: bool = false
) -> void:
	var use_radius: float = eff_radius if eff_radius > 0.0 else ability.radius
	var power_mult: float = AbilityRollSystem.get_ability_power_multiplier(profile, ability.id)
	var water_bonus: float = float(profile.call("get_attribute", "water")) if profile != null else 0.0
	var heal_amount: float = ability.base_power * power_mult + water_bonus
	if is_final:
		heal_amount *= 1.15
	var hot_mag: float = ability.status_magnitude * power_mult * (1.5 if is_final else 1.0)
	var healed_actor_ids: Array[int] = []
	var event_bus: Node = _get_autoload("EventBus")

	for hurtbox: Hurtbox in _find_hurtboxes_in_radius(origin, use_radius):
		var target_actor: Node3D = hurtbox.get_owner_actor()
		if target_actor == null:
			continue
		if CombatResolver.get_actor_team(target_actor) != Terms.Team.PLAYERS:
			continue
		var target_id: int = CombatResolver.get_actor_id(target_actor)
		if target_id in healed_actor_ids:
			continue
		healed_actor_ids.append(target_id)

		if target_actor.has_method("apply_heal"):
			target_actor.call("apply_heal", heal_amount, player_id)
		var target_pos: Vector3 = target_actor.global_position if target_actor.is_inside_tree() else target_actor.position
		if event_bus != null:
			event_bus.emit_signal("healing_applied", target_id, heal_amount, player_id, target_pos + Vector3(0.0, 0.9, 0.0))

		if ability.applies_status:
			var sc: StatusComponent = _find_status_component(target_actor)
			if sc != null:
				sc.apply_status(
					CombatTypes.StatusInstance.new(ability.status_type, ability.status_duration, hot_mag, player_id)
				)

	# Ensure caster gets healed even if they are not inside a Hurtbox tree query
	if owner_actor != null:
		var self_id: int = CombatResolver.get_actor_id(owner_actor)
		if not (self_id in healed_actor_ids):
			if owner_actor.has_method("apply_heal"):
				owner_actor.call("apply_heal", heal_amount, player_id)
			if event_bus != null:
				event_bus.emit_signal("healing_applied", self_id, heal_amount, player_id, origin + Vector3(0.0, 0.9, 0.0))
			if ability.applies_status:
				var self_sc: StatusComponent = _find_status_component(owner_actor)
				if self_sc != null:
					self_sc.apply_status(
						CombatTypes.StatusInstance.new(ability.status_type, ability.status_duration, hot_mag, player_id)
					)


func _apply_aoe_damage(
	center: Vector3,
	radius: float,
	base_packet: CombatTypes.DamagePacket,
	attacker_stats: Dictionary,
	cone_facing: Vector3 = Vector3.ZERO,
	min_dot: float = -2.0,
	knockback_speed: float = 6.0
) -> Array[Node3D]:
	var hit_actors: Array[Node3D] = []
	for hurtbox: Hurtbox in _find_hurtboxes_in_radius(center, radius):
		var target_actor: Node3D = hurtbox.get_owner_actor()
		if target_actor == null:
			continue
		if owner_actor != null and target_actor == owner_actor:
			continue
		var target_pos: Vector3 = target_actor.global_position if target_actor.is_inside_tree() else target_actor.position
		var offset: Vector3 = target_pos - center
		offset.y = 0.0

		if cone_facing != Vector3.ZERO and offset.length() > 1.2:
			var dir: Vector3 = offset.normalized()
			if dir.dot(cone_facing) < min_dot:
				continue

		var pkt: CombatTypes.DamagePacket = CombatTypes.DamagePacket.new()
		pkt.attacker_id = base_packet.attacker_id
		pkt.attacker_team = base_packet.attacker_team
		pkt.combat_category = base_packet.combat_category
		pkt.damage_type = base_packet.damage_type
		pkt.base_amount = base_packet.base_amount
		pkt.crit_chance = base_packet.crit_chance
		pkt.crit_multiplier = base_packet.crit_multiplier
		pkt.status_effects = base_packet.status_effects.duplicate()
		pkt.allow_friendly_fire = base_packet.allow_friendly_fire
		pkt.source_ability_id = base_packet.source_ability_id
		pkt.hit_position = target_pos + Vector3(0.0, 0.85, 0.0)
		if offset.length_squared() > 0.001:
			pkt.knockback = offset.normalized() * knockback_speed

		hurtbox.receive_hit(pkt, attacker_stats, owner_actor)
		hit_actors.append(target_actor)
	return hit_actors


func _find_hurtboxes_in_radius(center: Vector3, radius: float) -> Array[Hurtbox]:
	var found: Array[Hurtbox] = []
	if not is_inside_tree():
		return found
	var seen_actors: Array[int] = []
	for node: Node in get_tree().get_nodes_in_group("combat_hurtbox"):
		if not (node is Hurtbox) or not is_instance_valid(node) or node.is_queued_for_deletion():
			continue
		var hb: Hurtbox = node as Hurtbox
		var actor: Node3D = hb.get_owner_actor()
		if actor == null or not is_instance_valid(actor) or actor.is_queued_for_deletion():
			continue
		var actor_pos: Vector3 = actor.global_position if actor.is_inside_tree() else actor.position
		var flat_dist: float = Vector2(actor_pos.x - center.x, actor_pos.z - center.z).length()
		if flat_dist > radius:
			continue
		var aid: int = CombatResolver.get_actor_id(actor)
		if aid in seen_actors:
			continue
		seen_actors.append(aid)
		found.append(hb)
	return found


func _spawn_projectile(
	style: String,
	origin: Vector3,
	facing: Vector3,
	speed: float,
	packet: CombatTypes.DamagePacket,
	attacker_stats: Dictionary,
	max_dist: float,
	pierce_count: int = 0
) -> CombatProjectile:
	var proj: CombatProjectile = CombatProjectile.new()
	var parent_node: Node = _get_vfx_parent()
	if parent_node != null and is_instance_valid(parent_node):
		parent_node.add_child(proj)
	proj.setup(style, origin, facing, speed, packet, attacker_stats, owner_actor, max_dist, pierce_count)
	return proj


func _make_ability_packet(ability: CombatTypes.AbilityDef, profile: RefCounted, origin: Vector3) -> CombatTypes.DamagePacket:
	var stats: Dictionary = _build_stats(profile)
	var level_mult: float = AbilityRollSystem.get_ability_power_multiplier(profile, ability.id)
	var mods: Dictionary = stats.get("passive_modifiers", {}) as Dictionary
	var passive_dmg_mult: float = 1.0 + float(mods.get("bonus_damage_pct", 0.0))

	var pkt: CombatTypes.DamagePacket = CombatTypes.DamagePacket.new()
	pkt.attacker_id = player_id
	pkt.attacker_team = Terms.Team.PLAYERS
	pkt.combat_category = ability.combat_category
	pkt.damage_type = ability.damage_type
	pkt.base_amount = ability.base_power * level_mult * passive_dmg_mult
	pkt.crit_chance = CombatResolver.compute_crit_chance(pkt, stats)
	pkt.crit_multiplier = CombatResolver.compute_crit_multiplier(pkt, stats)
	pkt.source_ability_id = ability.id
	pkt.hit_position = origin
	pkt.allow_friendly_fire = bool(profile.get("is_in_pvp_arena")) if profile != null else false
	return pkt


func _build_stats(profile: RefCounted) -> Dictionary:
	var base_stats: Dictionary = {}
	if owner_actor != null and owner_actor.has_method("get_combat_stats"):
		base_stats = CombatResolver.get_actor_stats(owner_actor)
	elif profile != null:
		base_stats = { "attributes": profile.get("attributes") }

	if profile == null:
		return base_stats
	var passive_ids: Array = profile.get("passive_ability_ids") as Array
	if passive_ids == null or passive_ids.is_empty():
		return base_stats

	var mods: Dictionary = PassiveAbilityEngine.evaluate_profile(profile)
	var merged: Dictionary = base_stats.duplicate(true)
	var raw_attrs: Dictionary = merged.get("attributes", {}) as Dictionary
	var attrs: Dictionary = raw_attrs.duplicate(true)
	var elem: Dictionary = mods.get("elemental_bonuses", {}) as Dictionary
	for elem_key: Variant in elem.keys():
		var bonus_val: float = float(elem[elem_key])
		if bonus_val != 0.0:
			attrs[str(elem_key)] = float(attrs.get(str(elem_key), 0.0)) + bonus_val
	merged["attributes"] = attrs

	if float(mods.get("bonus_defense", 0.0)) > 0.0:
		var base_def: float = float(merged.get("defense", CombatResolver.get_attribute_value(base_stats, "defense")))
		merged["defense"] = base_def + float(mods["bonus_defense"])
	if float(mods.get("bonus_evasion", 0.0)) > 0.0:
		var base_eva: float = float(merged.get("evasion", CombatResolver.get_attribute_value(base_stats, "evasion") * 0.03))
		if base_eva >= 1.0:
			base_eva *= 0.03
		merged["evasion"] = base_eva + float(mods["bonus_evasion"])
	if float(mods.get("bonus_crit_chance", 0.0)) > 0.0:
		var base_cc: float = float(merged.get("crit_chance", 0.05 + CombatResolver.get_attribute_value(base_stats, "critical_chance") * 0.03))
		if base_cc >= 1.0:
			base_cc = 0.05 + base_cc * 0.03
		merged["crit_chance"] = base_cc + float(mods["bonus_crit_chance"])
	if float(mods.get("bonus_crit_damage", 0.0)) > 0.0:
		var base_cd: float = float(merged.get("crit_damage", CombatResolver.get_attribute_value(base_stats, "critical_damage") * 0.15))
		merged["crit_damage"] = base_cd + float(mods["bonus_crit_damage"])

	merged["passive_modifiers"] = mods
	return merged


func _resolve_origin(origin: Vector3) -> Vector3:
	if origin != Vector3.INF:
		return origin
	if owner_actor != null:
		return owner_actor.global_position if owner_actor.is_inside_tree() else owner_actor.position
	return Vector3.ZERO


func _resolve_facing(facing: Vector3) -> Vector3:
	var dir: Vector3 = facing
	if dir == Vector3.ZERO and owner_actor != null and owner_actor.has_method("get_facing_dir"):
		dir = owner_actor.call("get_facing_dir") as Vector3
	dir.y = 0.0
	if dir.length_squared() < 0.001:
		return Vector3.FORWARD
	return dir.normalized()


func _get_vfx_parent() -> Node:
	if is_inside_tree():
		if get_tree().current_scene != null:
			return get_tree().current_scene
		return get_tree().root
	if owner_actor != null:
		return owner_actor.get_parent()
	return null


func _find_status_component(actor: Node) -> StatusComponent:
	for child: Node in actor.get_children():
		if child is StatusComponent:
			return child as StatusComponent
	return null
