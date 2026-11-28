class_name AbilityRunner
extends Node
## Manages Active Ability cooldowns, Weapon-Ability Compatibility, resource costs,
## Ability execution, Solo Ability Synergies, and Cooperative Ability Synergies.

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


func _get_profile() -> Variant:
	var coop: Node = _get_autoload("CoopSession")
	if coop == null:
		return null
	return coop.call("get_player", player_id)


func can_cast_ability(slot_idx: int) -> Dictionary:
	var profile: Variant = _get_profile()
	if profile == null:
		return { "ok": false, "reason": "no_profile", "ability": null }
	if bool(profile.get("is_downed")) or (owner_actor != null and owner_actor.has_method("is_downed") and bool(owner_actor.call("is_downed"))):
		return { "ok": false, "reason": "downed", "ability": null }
	var ability_ids: Array[String] = profile.get("active_ability_ids") as Array[String]
	if slot_idx < 0 or slot_idx >= ability_ids.size():
		return { "ok": false, "reason": "empty_slot", "ability": null }

	var ability_id: String = ability_ids[slot_idx]
	return _can_cast_ability_def(profile, ability_id)


func _can_cast_ability_def(profile: Variant, ability_id: String) -> Dictionary:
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
	var profile: Variant = _get_profile()
	var check: Dictionary = can_cast_ability(slot_idx)
	var ability: CombatTypes.AbilityDef = check.get("ability", null) as CombatTypes.AbilityDef
	if not bool(check.get("ok", false)) or ability == null or profile == null:
		var failed_id: String = ability.id if ability != null else ""
		ability_failed.emit(player_id, failed_id, str(check.get("reason", "failed")))
		return false

	profile.set("mana", maxf(0.0, float(profile.get("mana")) - ability.mana_cost))
	profile.set("stamina", maxf(0.0, float(profile.get("stamina")) - ability.stamina_cost))
	_cooldowns[ability.id] = ability.cooldown

	var cast_origin: Vector3 = _resolve_origin(origin)
	var cast_facing: Vector3 = _resolve_facing(facing)
	_execute_ability(ability, profile, cast_origin, cast_facing)
	ability_cast.emit(player_id, ability.id, slot_idx)
	_register_and_check_coop_synergy(ability.id, cast_origin)
	return true


func trigger_synergy(
	origin: Vector3 = Vector3.INF,
	facing: Vector3 = Vector3.ZERO
) -> bool:
	var profile: Variant = _get_profile()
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
	_execute_synergy_burst(synergy, [player_id], cast_origin, cast_facing)
	return true


func _execute_ability(
	ability: CombatTypes.AbilityDef,
	profile: Variant,
	origin: Vector3,
	facing: Vector3
) -> void:
	var attacker_stats: Dictionary = _build_stats(profile)
	var vfx_parent: Node = _get_vfx_parent()
	var event_bus: Node = _get_autoload("EventBus")

	match ability.id:
		"flame_arc":
			CombatVFX.spawn_fire_wave(vfx_parent, origin, facing, ability.radius)
			if event_bus != null:
				event_bus.emit_signal("sfx_requested", "sword_swing", origin)
			var packet: CombatTypes.DamagePacket = _make_ability_packet(ability, profile, origin)
			_apply_aoe_damage(origin, ability.radius, packet, attacker_stats, facing, 0.05)

		"whirl_dash":
			CombatVFX.spawn_wind_vortex(vfx_parent, origin, ability.radius)
			if event_bus != null:
				event_bus.emit_signal("sfx_requested", "dodge", origin)
			if owner_actor != null and owner_actor.has_method("apply_knockback"):
				owner_actor.call("apply_knockback", facing * 9.5)
			var packet: CombatTypes.DamagePacket = _make_ability_packet(ability, profile, origin)
			_apply_aoe_damage(origin, ability.radius, packet, attacker_stats)

		"gale_gust":
			CombatVFX.spawn_wind_vortex(vfx_parent, origin + facing * 0.8, 1.8)
			if event_bus != null:
				event_bus.emit_signal("sfx_requested", "sword_swing", origin)
			var packet: CombatTypes.DamagePacket = _make_ability_packet(ability, profile, origin)
			packet.status_effects.append(
				CombatTypes.StatusInstance.new(Terms.StatusEffectType.SLOW, 2.5, 0.45, player_id)
			)
			_spawn_projectile("wind_bolt", origin + Vector3(0.0, 0.85, 0.0) + facing * 0.8, facing, 14.0, packet, attacker_stats, ability.range_distance)

		"frost_lance":
			if event_bus != null:
				event_bus.emit_signal("sfx_requested", "sword_swing", origin)
			var packet: CombatTypes.DamagePacket = _make_ability_packet(ability, profile, origin)
			if ability.applies_status:
				packet.status_effects.append(
					CombatTypes.StatusInstance.new(ability.status_type, ability.status_duration, ability.status_magnitude, player_id)
				)
			_spawn_projectile("frost_lance", origin + Vector3(0.0, 0.85, 0.0) + facing * 0.8, facing, 16.0, packet, attacker_stats, ability.range_distance)

		"mending_bloom":
			CombatVFX.spawn_healing_bloom(vfx_parent, origin, ability.radius)
			if event_bus != null:
				event_bus.emit_signal("sfx_requested", "potion", origin)
			_apply_mending_bloom(ability, profile, origin)

		_:
			CombatVFX.spawn_slash_arc(vfx_parent, origin, facing, ability.accent_color, ability.radius)
			var fallback_pkt: CombatTypes.DamagePacket = _make_ability_packet(ability, profile, origin)
			_apply_aoe_damage(origin, ability.radius, fallback_pkt, attacker_stats)


func _register_and_check_coop_synergy(ability_id: String, origin: Vector3) -> void:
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
		var syn: CombatTypes.SynergyDef = CombatTypes.find_synergy(other_ab, ability_id, true)
		if syn != null:
			matched_idx = i
			matched_synergy = syn
			break

	if matched_synergy != null and matched_idx >= 0:
		var partner_entry: Dictionary = _recent_ability_fields[matched_idx]
		var partner_pid: int = int(partner_entry.get("player_id", -1))
		var partner_pos: Vector3 = partner_entry.get("position", origin) as Vector3
		_recent_ability_fields.remove_at(matched_idx)

		var center: Vector3 = (origin + partner_pos) * 0.5
		var participants: Array[int] = [partner_pid, player_id]
		_execute_synergy_burst(matched_synergy, participants, center, _resolve_facing(Vector3.ZERO))
		return

	_recent_ability_fields.append({
		"ability_id": ability_id,
		"player_id": player_id,
		"position": origin,
		"time": now,
	})


func _execute_synergy_burst(
	synergy: CombatTypes.SynergyDef,
	player_ids: Array[int],
	center: Vector3,
	facing: Vector3
) -> void:
	var profile: Variant = _get_profile()
	var attacker_stats: Dictionary = _build_stats(profile)

	var pkt: CombatTypes.DamagePacket = CombatTypes.DamagePacket.new()
	pkt.attacker_id = player_id
	pkt.attacker_team = Terms.Team.PLAYERS
	pkt.combat_category = synergy.combat_category
	pkt.damage_type = synergy.damage_type
	pkt.base_amount = synergy.bonus_damage
	pkt.crit_chance = CombatResolver.compute_crit_chance(pkt, attacker_stats)
	pkt.crit_multiplier = CombatResolver.compute_crit_multiplier(pkt, attacker_stats)
	pkt.source_ability_id = synergy.id
	pkt.hit_position = center

	if synergy.id == "rime_squall":
		pkt.status_effects.append(
			CombatTypes.StatusInstance.new(Terms.StatusEffectType.SLOW, 3.5, 0.45, player_id)
		)
	elif synergy.id == "ember_cyclone" and owner_actor != null and owner_actor.has_method("apply_knockback"):
		owner_actor.call("apply_knockback", facing * 6.0)

	_apply_aoe_damage(center, synergy.radius, pkt, attacker_stats)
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
	profile: Variant,
	origin: Vector3
) -> void:
	var water_bonus: float = float(profile.call("get_attribute", "water")) if profile != null else 0.0
	var heal_amount: float = ability.base_power + water_bonus
	var healed_actor_ids: Array[int] = []
	var event_bus: Node = _get_autoload("EventBus")

	for hurtbox: Hurtbox in _find_hurtboxes_in_radius(origin, ability.radius):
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
					CombatTypes.StatusInstance.new(ability.status_type, ability.status_duration, ability.status_magnitude, player_id)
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
						CombatTypes.StatusInstance.new(ability.status_type, ability.status_duration, ability.status_magnitude, player_id)
					)


func _apply_aoe_damage(
	center: Vector3,
	radius: float,
	base_packet: CombatTypes.DamagePacket,
	attacker_stats: Dictionary,
	cone_facing: Vector3 = Vector3.ZERO,
	min_dot: float = -2.0
) -> void:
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
			pkt.knockback = offset.normalized() * 6.0

		hurtbox.receive_hit(pkt, attacker_stats, owner_actor)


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
	max_dist: float
) -> CombatProjectile:
	var proj: CombatProjectile = CombatProjectile.new()
	var parent_node: Node = _get_vfx_parent()
	if parent_node != null and is_instance_valid(parent_node):
		parent_node.add_child(proj)
	proj.setup(style, origin, facing, speed, packet, attacker_stats, owner_actor, max_dist)
	return proj


func _make_ability_packet(ability: CombatTypes.AbilityDef, profile: Variant, origin: Vector3) -> CombatTypes.DamagePacket:
	var stats: Dictionary = _build_stats(profile)
	var pkt: CombatTypes.DamagePacket = CombatTypes.DamagePacket.new()
	pkt.attacker_id = player_id
	pkt.attacker_team = Terms.Team.PLAYERS
	pkt.combat_category = ability.combat_category
	pkt.damage_type = ability.damage_type
	pkt.base_amount = ability.base_power
	pkt.crit_chance = CombatResolver.compute_crit_chance(pkt, stats)
	pkt.crit_multiplier = CombatResolver.compute_crit_multiplier(pkt, stats)
	pkt.source_ability_id = ability.id
	pkt.hit_position = origin
	return pkt


func _build_stats(profile: Variant) -> Dictionary:
	if owner_actor != null and owner_actor.has_method("get_combat_stats"):
		return CombatResolver.get_actor_stats(owner_actor)
	if profile != null:
		return { "attributes": profile.get("attributes") }
	return {}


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
