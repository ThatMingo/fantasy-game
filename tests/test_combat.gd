extends SceneTree
## Headless automated test suite for the combat subsystem.
## Run with:
##   HOME=/tmp/godot_home /Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script res://tests/test_combat.gd

var _failures: Array[String] = []


class MockActor extends Node3D:
	var actor_id: int = 0
	var team: Terms.Team = Terms.Team.PLAYERS
	var hp: float = 100.0
	var max_hp: float = 100.0
	var stats: Dictionary = {}
	var blocking: bool = false
	var parry_window: bool = false
	var invulnerable: bool = false
	var downed: bool = false
	var facing_dir: Vector3 = Vector3.FORWARD
	var last_stagger: float = 0.0
	var last_knockback: Vector3 = Vector3.ZERO
	var speed_multiplier: float = 1.0
	var confused: bool = false
	var hurtbox: Hurtbox = null
	var status_comp: StatusComponent = null

	func _init(p_id: int, p_team: Terms.Team, p_hp: float = 100.0) -> void:
		actor_id = p_id
		team = p_team
		hp = p_hp
		max_hp = p_hp
		hurtbox = Hurtbox.new()
		hurtbox.set_owner_actor(self)
		add_child(hurtbox)
		status_comp = StatusComponent.new()
		status_comp.set_owner_actor(self)
		add_child(status_comp)

	func get_combat_stats() -> Dictionary:
		return stats

	func is_blocking() -> bool:
		return blocking

	func is_parry_window() -> bool:
		return parry_window

	func is_invulnerable() -> bool:
		return invulnerable

	func is_downed() -> bool:
		return downed

	func get_facing_dir() -> Vector3:
		return facing_dir

	func apply_damage_result(result: CombatTypes.DamageResult, _packet: CombatTypes.DamagePacket) -> void:
		hp = maxf(0.0, hp - result.final_amount)
		if hp <= 0.0:
			downed = true

	func apply_heal(amount: float, _source_player_id: int) -> void:
		hp = minf(max_hp, hp + amount)

	func apply_stagger(duration: float) -> void:
		last_stagger = duration

	func apply_knockback(impulse: Vector3) -> void:
		last_knockback += impulse

	func set_speed_multiplier(mult: float) -> void:
		speed_multiplier = mult

	func set_confused(c: bool) -> void:
		confused = c


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)
		push_error("ASSERT FAILED: " + msg)


func _assert_approx(a: float, b: float, msg: String, eps: float = 0.01) -> void:
	if absf(a - b) > eps:
		_failures.append("%s (got %.4f, expected %.4f)" % [msg, a, b])
		push_error("ASSERT FAILED: %s (got %.4f, expected %.4f)" % [msg, a, b])


func _initialize() -> void:
	call_deferred("_run_all_tests")


func _run_all_tests() -> void:
	_test_friendly_fire_and_pvp()
	_test_attribute_scaling_and_defense()
	_test_crit_and_evasion()
	_test_defensive_mechanics()
	_test_status_effects()
	_test_hitbox_dedup_and_projectile()
	_test_abilities_and_synergies()

	if _failures.is_empty():
		print("TEST_COMBAT_PASS")
		quit(0)
	else:
		printerr("TEST_COMBAT_FAIL (%d failures):" % _failures.size())
		for f: String in _failures:
			printerr("  - " + f)
		quit(1)


func _test_friendly_fire_and_pvp() -> void:
	var pkt: CombatTypes.DamagePacket = CombatTypes.DamagePacket.new()
	pkt.attacker_id = 0
	pkt.attacker_team = Terms.Team.PLAYERS
	pkt.damage_type = Terms.DamageType.FIRE
	pkt.base_amount = 20.0
	pkt.crit_chance = 0.0
	pkt.knockback = Vector3(4.0, 0.0, 0.0)

	var flags_ally: Dictionary = { "team": Terms.Team.PLAYERS }
	var res_ff: CombatTypes.DamageResult = CombatResolver.resolve_hit(pkt, {}, {}, flags_ally, 0.99, 0.99)
	_assert(res_ff.was_friendly_blocked, "Teammate hit must set was_friendly_blocked")
	_assert_approx(res_ff.final_amount, 0.0, "Teammate hit must deal 0 damage")
	_assert(not CombatResolver.can_apply_status(res_ff), "Friendly blocked hit must not apply status")
	_assert(CombatResolver.compute_knockback(pkt, res_ff) == Vector3.ZERO, "Friendly blocked hit must have zero knockback")

	# PvP Arena exception: allow_friendly_fire = true
	pkt.allow_friendly_fire = true
	var res_pvp: CombatTypes.DamageResult = CombatResolver.resolve_hit(pkt, {}, {}, flags_ally, 0.99, 0.99)
	_assert(not res_pvp.was_friendly_blocked, "PvP Arena packet should allow friendly fire")
	_assert_approx(res_pvp.final_amount, 20.0, "PvP Arena packet should deal full damage")


func _test_attribute_scaling_and_defense() -> void:
	var atk_stats: Dictionary = {
		"attributes": {
			"strength": 5,
			"fire": 7,
			"wind": 3,
		}
	}
	var def_stats: Dictionary = { "defense": 4.0 }
	var def_flags: Dictionary = { "team": Terms.Team.ENEMIES }

	var phys_pkt: CombatTypes.DamagePacket = CombatTypes.DamagePacket.new()
	phys_pkt.attacker_team = Terms.Team.PLAYERS
	phys_pkt.damage_type = Terms.DamageType.PHYSICAL
	phys_pkt.base_amount = 13.0
	phys_pkt.crit_chance = 0.0

	var res_phys: CombatTypes.DamageResult = CombatResolver.resolve_hit(phys_pkt, atk_stats, def_stats, def_flags, 0.99, 0.99)
	# 13 + 5 (strength) - 4 (defense) = 14
	_assert_approx(res_phys.final_amount, 14.0, "Physical scaling +1/Strength minus Defense")

	var fire_pkt: CombatTypes.DamagePacket = CombatTypes.DamagePacket.new()
	fire_pkt.attacker_team = Terms.Team.PLAYERS
	fire_pkt.damage_type = Terms.DamageType.FIRE
	fire_pkt.base_amount = 14.0
	fire_pkt.crit_chance = 0.0

	var res_fire: CombatTypes.DamageResult = CombatResolver.resolve_hit(fire_pkt, atk_stats, def_stats, def_flags, 0.99, 0.99)
	# 14 + 7 (fire) - 4 (defense) = 17
	_assert_approx(res_fire.final_amount, 17.0, "Fire scaling +1/Fire minus Defense")

	# High defense still clamps to minimum 1.0 readable damage
	var tank_stats: Dictionary = { "defense": 99.0 }
	var res_min: CombatTypes.DamageResult = CombatResolver.resolve_hit(phys_pkt, atk_stats, tank_stats, def_flags, 0.99, 0.99)
	_assert_approx(res_min.final_amount, 1.0, "High defense clamps to minimum 1.0 damage")


func _test_crit_and_evasion() -> void:
	var pkt: CombatTypes.DamagePacket = CombatTypes.DamagePacket.new()
	pkt.attacker_team = Terms.Team.PLAYERS
	pkt.damage_type = Terms.DamageType.WIND
	pkt.base_amount = 10.0
	pkt.crit_chance = 0.25

	var atk_stats: Dictionary = {
		"attributes": { "wind": 2, "critical_damage": 2 }, # 2.0 + 0.30 = 2.3x
	}
	var def_stats: Dictionary = {
		"defense": 2.0,
		"evasion": 30.0, # 30 * 0.03 = 0.90 -> capped at 0.45
	}
	var def_flags: Dictionary = { "team": Terms.Team.ENEMIES }

	_assert_approx(CombatResolver.compute_evasion_chance(def_stats), 0.45, "Evasion chance must cap at 45%")

	# Roll evade = 0.40 (< 0.45) -> miss
	var res_evade: CombatTypes.DamageResult = CombatResolver.resolve_hit(pkt, atk_stats, def_stats, def_flags, 0.40, 0.01)
	_assert(res_evade.was_evaded, "Evasion roll below 0.45 must evade")
	_assert_approx(res_evade.final_amount, 0.0, "Evaded hit deals 0 damage")

	# Roll evade = 0.46 (>= 0.45) -> hits; roll crit = 0.10 (< 0.25) -> crits!
	var res_crit: CombatTypes.DamageResult = CombatResolver.resolve_hit(pkt, atk_stats, def_stats, def_flags, 0.46, 0.10)
	_assert(not res_evade.was_crit and res_crit.was_crit, "Crit roll below crit_chance must crit")
	# (10 + 2 - 2) * 2.3 = 23.0
	_assert_approx(res_crit.final_amount, 23.0, "Crit applies 2.0 + crit_damage_bonus multiplier")


func _test_defensive_mechanics() -> void:
	var attacker: MockActor = MockActor.new(10, Terms.Team.ENEMIES)
	var defender: MockActor = MockActor.new(0, Terms.Team.PLAYERS)
	root.add_child(attacker)
	root.add_child(defender)

	var pkt: CombatTypes.DamagePacket = CombatTypes.DamagePacket.new()
	pkt.attacker_id = 10
	pkt.attacker_team = Terms.Team.ENEMIES
	pkt.damage_type = Terms.DamageType.PHYSICAL
	pkt.base_amount = 20.0
	pkt.crit_chance = 0.0
	pkt.knockback = Vector3(10.0, 0.0, 0.0)
	pkt.status_effects.append(CombatTypes.StatusInstance.new(Terms.StatusEffectType.POISON, 3.0, 2.0, 10))

	# 1. Dodge Invulnerability
	defender.invulnerable = true
	var res_invuln: CombatTypes.DamageResult = defender.hurtbox.receive_hit(pkt, {}, attacker)
	_assert_approx(res_invuln.final_amount, 0.0, "Invulnerable defender takes 0 damage")
	_assert(not defender.status_comp.has_status(Terms.StatusEffectType.POISON), "Invulnerable defender gets no status")
	defender.invulnerable = false

	# 2. Block (65% reduction, halved knockback)
	defender.blocking = true
	var hp_before_block: float = defender.hp
	var res_block: CombatTypes.DamageResult = defender.hurtbox.receive_hit(pkt, {}, attacker)
	_assert(res_block.was_blocked, "Blocking sets was_blocked")
	_assert_approx(res_block.final_amount, 7.0, "Block reduces 20 damage by 65% to 7.0")
	_assert_approx(defender.hp, hp_before_block - 7.0, "Defender HP reduced by blocked damage")
	_assert_approx(defender.last_knockback.x, 5.0, "Block halves knockback impulse")
	defender.blocking = false

	# 3. Parry (0 damage, was_parried, staggers attacker)
	defender.parry_window = true
	var hp_before_parry: float = defender.hp
	var res_parry: CombatTypes.DamageResult = defender.hurtbox.receive_hit(pkt, {}, attacker)
	_assert(res_parry.was_parried, "Parry window sets was_parried")
	_assert_approx(res_parry.final_amount, 0.0, "Parried hit deals 0 damage")
	_assert_approx(defender.hp, hp_before_parry, "Parried hit leaves defender HP unchanged")
	_assert(attacker.last_stagger > 0.5, "Parry staggers attacker")
	defender.parry_window = false

	attacker.queue_free()
	defender.queue_free()


func _test_status_effects() -> void:
	var actor: MockActor = MockActor.new(5, Terms.Team.ENEMIES, 100.0)
	root.add_child(actor)

	# Poison DoT
	actor.status_comp.apply_status(CombatTypes.StatusInstance.new(Terms.StatusEffectType.POISON, 3.2, 5.0, 0))
	_assert(actor.status_comp.has_status(Terms.StatusEffectType.POISON), "Poison active after apply")
	actor.status_comp.step(1.0)
	_assert_approx(actor.hp, 95.0, "Poison deals 5 damage on tick 1")
	actor.status_comp.step(1.0)
	_assert_approx(actor.hp, 90.0, "Poison deals 5 damage on tick 2")

	# Slow 0.55x + expiry restore
	actor.status_comp.apply_status(CombatTypes.StatusInstance.new(Terms.StatusEffectType.SLOW, 2.0, 0.45, 0))
	_assert_approx(actor.speed_multiplier, 0.55, "Slow sets speed_multiplier to 0.55")
	actor.status_comp.step(2.1)
	_assert(not actor.status_comp.has_status(Terms.StatusEffectType.SLOW), "Slow expires after duration")
	_assert_approx(actor.speed_multiplier, 1.0, "Speed multiplier restores to 1.0 on Slow expiry")

	# Confusion flag + expiry restore
	actor.status_comp.apply_status(CombatTypes.StatusInstance.new(Terms.StatusEffectType.CONFUSION, 1.5, 1.0, 0))
	_assert(actor.confused, "Confusion sets confused=true")
	actor.status_comp.step(1.6)
	_assert(not actor.confused, "Confusion restores confused=false on expiry")

	# Healing over Time
	actor.hp = 60.0
	actor.status_comp.apply_status(CombatTypes.StatusInstance.new(Terms.StatusEffectType.HEALING_OVER_TIME, 3.2, 6.0, 1))
	actor.status_comp.step(1.0)
	_assert_approx(actor.hp, 66.0, "HoT restores 6 HP on tick 1")
	actor.status_comp.step(1.0)
	_assert_approx(actor.hp, 72.0, "HoT restores 6 HP on tick 2")

	actor.queue_free()


func _test_hitbox_dedup_and_projectile() -> void:
	var attacker: MockActor = MockActor.new(1, Terms.Team.PLAYERS)
	var enemy: MockActor = MockActor.new(20, Terms.Team.ENEMIES, 80.0)
	root.add_child(attacker)
	root.add_child(enemy)

	var hitbox: Hitbox = Hitbox.new()
	hitbox.set_owner_actor(attacker)
	attacker.add_child(hitbox)

	var pkt: CombatTypes.DamagePacket = CombatTypes.DamagePacket.new()
	pkt.attacker_id = 1
	pkt.attacker_team = Terms.Team.PLAYERS
	pkt.damage_type = Terms.DamageType.PHYSICAL
	pkt.base_amount = 15.0
	pkt.crit_chance = 0.0

	hitbox.activate(pkt, 0.25, {}, attacker)
	hitbox._try_hit_area(enemy.hurtbox)
	hitbox._try_hit_area(enemy.hurtbox) # Duplicate overlap in same swing must be ignored
	_assert_approx(enemy.hp, 65.0, "Hitbox deduplicates multiple hits on same target per swing")
	hitbox.deactivate()

	# Projectile step & hit resolution test
	var proj: CombatProjectile = CombatProjectile.new()
	root.add_child(proj)
	var proj_pkt: CombatTypes.DamagePacket = CombatTypes.DamagePacket.new()
	proj_pkt.attacker_id = 1
	proj_pkt.attacker_team = Terms.Team.PLAYERS
	proj_pkt.damage_type = Terms.DamageType.ICE
	proj_pkt.base_amount = 12.0
	proj_pkt.crit_chance = 0.0
	proj_pkt.status_effects.append(CombatTypes.StatusInstance.new(Terms.StatusEffectType.SLOW, 3.0, 0.35, 1))
	proj.setup("frost_lance", Vector3.ZERO, Vector3(1.0, 0.0, 0.0), 10.0, proj_pkt, {}, attacker, 10.0)
	proj.step(0.5)
	_assert_approx(proj.global_position.x, 5.0, "CombatProjectile advances along velocity on step")

	# Friendly hurtbox ignored on projectile pass-through
	var ally: MockActor = MockActor.new(2, Terms.Team.PLAYERS, 100.0)
	root.add_child(ally)
	proj._on_area_entered(ally.hurtbox)
	_assert_approx(ally.hp, 100.0, "CombatProjectile ignores teammate hurtbox when allow_friendly_fire=false")

	# Enemy hurtbox hit applies damage + Slow status + queues free
	proj._on_area_entered(enemy.hurtbox)
	_assert_approx(enemy.hp, 53.0, "CombatProjectile deals 12 damage on enemy hurtbox hit")
	_assert(enemy.status_comp.has_status(Terms.StatusEffectType.SLOW), "CombatProjectile applies Slow status on hit")

	attacker.queue_free()
	ally.queue_free()
	enemy.queue_free()
	proj.queue_free()


func _test_abilities_and_synergies() -> void:
	var coop: Node = root.get_node("CoopSession")
	var bus: Node = root.get_node("EventBus")
	coop.call("reset_default_couch_session")
	AbilityRunner.clear_synergy_registry()

	var p0: MockActor = MockActor.new(0, Terms.Team.PLAYERS, 100.0)
	var p1: MockActor = MockActor.new(1, Terms.Team.PLAYERS, 100.0)
	var enemy: MockActor = MockActor.new(99, Terms.Team.ENEMIES, 300.0)
	p0.position = Vector3(0.0, 0.0, 0.0)
	p1.position = Vector3(3.0, 0.0, 0.0) # Within 6.5m cooperative synergy radius
	enemy.position = Vector3(1.5, 0.0, -1.5)
	root.add_child(p0)
	root.add_child(p1)
	root.add_child(enemy)

	var pip_profile: RefCounted = coop.call("get_player", 0) as RefCounted
	p0.stats = { "attributes": pip_profile.get("attributes") }
	var clover_profile: RefCounted = coop.call("get_player", 1) as RefCounted
	p1.stats = { "attributes": clover_profile.get("attributes") }

	var runner0: AbilityRunner = AbilityRunner.new()
	runner0.setup(0, p0)
	p0.add_child(runner0)

	var runner1: AbilityRunner = AbilityRunner.new()
	runner1.setup(1, p1)
	p1.add_child(runner1)

	# Weapon compatibility check: flame_arc requires sword; hunters_bow must fail
	pip_profile.set("weapon_id", "hunters_bow")
	var compat_check: Dictionary = runner0.can_cast_ability(0)
	_assert(not bool(compat_check.get("ok", true)), "flame_arc must be incompatible with hunters_bow")
	_assert(str(compat_check.get("reason", "")) == "incompatible_weapon", "Incompatible reason reported")
	pip_profile.set("weapon_id", "ember_blade")

	# Listen for EventBus.synergy_triggered
	var triggered_synergies: Array[String] = []
	var syn_cb: Callable = func(syn: CombatTypes.SynergyDef, _pids: Array[int], _pos: Vector3) -> void:
		triggered_synergies.append(syn.id)
	bus.connect("synergy_triggered", syn_cb)

	# 1. Solo Ability Synergy: Pip triggers Ember Cyclone (flame_arc + whirl_dash)
	var enemy_hp_before_solo: float = enemy.hp
	var p1_hp_before_solo: float = p1.hp
	var solo_ok: bool = runner0.trigger_synergy(p0.position, Vector3.FORWARD)
	_assert(solo_ok, "Solo synergy ember_cyclone must trigger for Pip")
	_assert("ember_cyclone" in triggered_synergies, "EventBus.synergy_triggered emitted for ember_cyclone")
	_assert(enemy.hp < enemy_hp_before_solo, "Ember Cyclone deals AoE damage to nearby enemy")
	_assert_approx(p1.hp, p1_hp_before_solo, "Ember Cyclone deals ZERO friendly fire to teammate")
	_assert(runner0.is_on_cooldown("flame_arc") and runner0.is_on_cooldown("whirl_dash"), "Solo synergy puts both abilities on cooldown")

	# Reset cooldowns & resources for cooperative synergy test
	runner0.step(10.0)
	pip_profile.set("mana", pip_profile.call("get_effective_max_mana"))
	pip_profile.set("stamina", pip_profile.call("get_effective_max_stamina"))

	# 2. Cooperative Ability Synergy: P0 casts flame_arc, P1 casts gale_gust within 6.5m and 2.5s -> Blazing Tempest!
	var p0_cast: bool = runner0.trigger_ability(0, p0.position, Vector3.FORWARD)
	_assert(p0_cast, "P0 flame_arc casts successfully")

	var enemy_hp_before_coop: float = enemy.hp
	var p0_hp_before_coop: float = p0.hp
	var p1_cast: bool = runner1.trigger_ability(0, p1.position, Vector3.FORWARD)
	_assert(p1_cast, "P1 gale_gust casts successfully")
	_assert("blazing_tempest" in triggered_synergies, "Cooperative synergy blazing_tempest triggered!")
	_assert(enemy.hp < enemy_hp_before_coop, "Blazing Tempest deals bonus AoE damage to enemy")
	_assert_approx(p0.hp, p0_hp_before_coop, "Blazing Tempest deals ZERO friendly fire to P0")

	# 3. Cooperative synergy expiry window (>2.5s) must NOT trigger
	runner0.step(10.0)
	runner1.step(10.0)
	AbilityRunner.clear_synergy_registry()
	triggered_synergies.clear()
	runner0.trigger_ability(0, p0.position, Vector3.FORWARD)
	AbilityRunner.advance_synergy_clock_for_test(3.0)
	runner1.trigger_ability(0, p1.position, Vector3.FORWARD)
	_assert(not ("blazing_tempest" in triggered_synergies), "Expired >2.5s window must not trigger cooperative synergy")

	# 4. Mending Bloom heals nearby ally + caster and applies HoT
	runner1.step(10.0)
	clover_profile.set("mana", clover_profile.call("get_effective_max_mana"))
	p0.hp = 50.0
	p1.hp = 50.0
	var bloom_ok: bool = runner1.trigger_ability(1, p1.position, Vector3.FORWARD)
	_assert(bloom_ok, "Clover mending_bloom casts successfully")
	_assert(p0.hp > 50.0 and p1.hp > 50.0, "Mending Bloom heals both caster and nearby teammate")
	_assert(p0.status_comp.has_status(Terms.StatusEffectType.HEALING_OVER_TIME), "Mending Bloom applies HoT to nearby teammate")

	# 5. Rime Squall cooperative synergy (frost_lance + gale_gust)
	runner0.step(10.0)
	runner1.step(10.0)
	AbilityRunner.clear_synergy_registry()
	triggered_synergies.clear()
	pip_profile.set("active_ability_ids", ["frost_lance", "whirl_dash"] as Array[String])
	pip_profile.set("mana", pip_profile.call("get_effective_max_mana"))
	clover_profile.set("mana", clover_profile.call("get_effective_max_mana"))
	_assert(runner0.trigger_ability(0, p0.position, Vector3.FORWARD), "P0 frost_lance casts successfully")
	_assert(runner1.trigger_ability(0, p1.position, Vector3.FORWARD), "P1 gale_gust casts successfully")
	_assert("rime_squall" in triggered_synergies, "Cooperative synergy rime_squall triggered!")

	if bus.is_connected("synergy_triggered", syn_cb):
		bus.disconnect("synergy_triggered", syn_cb)

	p0.queue_free()
	p1.queue_free()
	enemy.queue_free()
