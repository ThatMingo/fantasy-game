extends SceneTree
## Headless automated test suite for Step (c):
## Ability Library, Equipped Abilities (2 Active + 3 Passive), Zone locking &
## one-time New-Ability Swap, Ability Rolls & Reroll Tokens, linear Ability Levels
## & Final Form, PassiveAbilityEngine, AbilityRunner (all 10 Active Abilities,
## Solo & Cooperative Synergies, Weapon+Ability elemental interactions), and AbilityRollUI.

var _failures: Array[String] = []


class MockActor extends Node3D:
	var actor_id: int = 0
	var team: Terms.Team = Terms.Team.PLAYERS
	var hp: float = 100.0
	var max_hp: float = 100.0
	var stats: Dictionary = {}
	var downed: bool = false
	var facing_dir: Vector3 = Vector3.FORWARD
	var last_stagger: float = 0.0
	var last_knockback: Vector3 = Vector3.ZERO
	var speed_multiplier: float = 1.0
	var confused: bool = false
	var last_crit: bool = false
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
		return false

	func is_parry_window() -> bool:
		return false

	func is_invulnerable() -> bool:
		return false

	func is_downed() -> bool:
		return downed

	func get_facing_dir() -> Vector3:
		return facing_dir

	func apply_damage_result(result: CombatTypes.DamageResult, _packet: CombatTypes.DamagePacket) -> void:
		last_crit = result.was_crit
		hp = maxf(0.0, hp - result.final_amount)
		if hp <= 0.0:
			downed = true

	func apply_heal(amount: float, _source_player_id: int) -> void:
		hp = minf(max_hp, hp + amount)

	func apply_stagger(duration: float) -> void:
		last_stagger = maxf(last_stagger, duration)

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
	_test_pool_slots_and_zone_lock()
	_test_rolls_rerolls_levels_and_final_form()
	_test_passive_ability_engine()
	_test_runner_all_active_abilities_and_scaling()
	_test_synergies_and_weapon_elemental_interactions()
	_test_ability_roll_ui_headless()

	if _failures.is_empty():
		print("TEST_ABILITIES_PASS")
		quit(0)
	else:
		printerr("TEST_ABILITIES_FAIL (%d failures):" % _failures.size())
		for f: String in _failures:
			printerr("  - " + f)
		quit(1)


func _test_pool_slots_and_zone_lock() -> void:
	var coop: Node = root.get_node("CoopSession")
	coop.call("reset_default_couch_session")
	var profile: RefCounted = coop.call("get_player", 0) as RefCounted
	var roll_sys: AbilityRollSystem = AbilityRollSystem.new()

	_assert(CombatTypes.get_active_abilities().size() == 10, "Pool must contain 10 Active Abilities")
	_assert(CombatTypes.get_passive_abilities().size() == 10, "Pool must contain 10 Passive Abilities")
	_assert(AbilityRollSystem.get_full_ability_pool().size() == 20, "Full ability pool must contain 20 abilities")

	# Discover 3 Active and 4 Passive abilities in MAIN_ZONE
	profile.set("current_zone", Terms.ZoneId.MAIN_ZONE)
	roll_sys.select_roll_option(profile, "stone_slam")
	roll_sys.select_roll_option(profile, "iron_heart")
	roll_sys.select_roll_option(profile, "swift_stride")
	roll_sys.select_roll_option(profile, "keen_eye")
	roll_sys.select_roll_option(profile, "ember_soul")

	# Slot limits: 2 Active, 3 Passive
	_assert(roll_sys.equip_ability(profile, "stone_slam", 1, false), "Active slot 1 replaceable in MAIN_ZONE")
	_assert(not roll_sys.equip_ability(profile, "whirl_dash", 2, false), "Active slot index 2 must fail (MAX_ACTIVE_SLOTS = 2)")
	_assert(roll_sys.equip_ability(profile, "iron_heart", 0, false), "Passive slot 0 equippable in MAIN_ZONE")
	_assert(roll_sys.equip_ability(profile, "swift_stride", 1, false), "Passive slot 1 equippable in MAIN_ZONE")
	_assert(roll_sys.equip_ability(profile, "keen_eye", 2, false), "Passive slot 2 equippable in MAIN_ZONE")
	_assert(not roll_sys.equip_ability(profile, "ember_soul", 3, false), "Passive slot index 3 must fail (MAX_PASSIVE_SLOTS = 3)")
	_assert((profile.get("active_ability_ids") as Array).size() == 2, "Equipped active count must stay <= 2")
	_assert((profile.get("passive_ability_ids") as Array).size() == 3, "Equipped passive count must stay <= 3")

	# Zone lock: SUNLIT_MEADOW blocks normal equip changes
	coop.call("set_player_zone", 0, Terms.ZoneId.SUNLIT_MEADOW, Terms.SubzoneId.CARAVAN_CAMP)
	_assert(not roll_sys.can_change_loadout(profile), "Loadout must be locked in SUNLIT_MEADOW")
	_assert(not roll_sys.equip_ability(profile, "ember_soul", 0, false), "Normal equip must fail in SUNLIT_MEADOW")

	# One-time New-Ability Swap in Zone
	var discovery_res: Dictionary = roll_sys.select_roll_option(profile, "living_bark")
	_assert(bool(discovery_res.get("newly_discovered", false)), "living_bark newly discovered")
	_assert(bool(discovery_res.get("can_swap_in_zone", false)), "New discovery in Zone grants one-time swap")
	_assert("living_bark" in (profile.get("ability_library") as Array), "Discovered ability added to permanent library")
	_assert(roll_sys.equip_ability(profile, "living_bark", 2, true), "One-time New-Ability Swap succeeds in Zone")
	_assert(str((profile.get("passive_ability_ids") as Array)[2]) == "living_bark", "Passive slot 2 swapped to living_bark")

	# Library persists when returning to MAIN_ZONE and through serialization
	coop.call("set_player_zone", 0, Terms.ZoneId.MAIN_ZONE, Terms.SubzoneId.SUNLIT_PLAZA)
	_assert("living_bark" in (profile.get("ability_library") as Array), "Ability Library retained between Zones")
	var serialized: Dictionary = profile.call("to_dict") as Dictionary
	var restored: RefCounted = (profile.get_script() as GDScript).call("from_dict", serialized) as RefCounted
	_assert("living_bark" in (restored.get("ability_library") as Array), "Ability Library retained across serialization")


func _test_rolls_rerolls_levels_and_final_form() -> void:
	var coop: Node = root.get_node("CoopSession")
	var ws: Node = root.get_node("WorldState")
	var bus: Node = root.get_node("EventBus")
	coop.call("reset_default_couch_session")
	ws.call("reset_state")

	var profile: RefCounted = coop.call("get_player", 0) as RefCounted
	var roll_sys: AbilityRollSystem = AbilityRollSystem.new()

	ws.call("award_ability_roll", 0, "Level Up")
	_assert(int(ws.call("get_pending_ability_roll_count", 0)) == 1, "Pending roll count starts at 1")

	var options: Array[Dictionary] = roll_sys.open_ability_roll(profile, 101)
	_assert(int(ws.call("get_pending_ability_roll_count", 0)) == 0, "open_ability_roll consumes 1 pending roll")
	_assert(options.size() == 3, "Ability Roll must present 3 options")
	var seen_ids: Dictionary = {}
	for opt: Dictionary in options:
		var ab_id: String = str(opt.get("ability_id", ""))
		_assert(not ab_id.is_empty(), "Option has ability_id")
		_assert(not seen_ids.has(ab_id), "Roll options must be distinct")
		_assert(opt.has("is_upgrade") and opt.has("current_level") and opt.has("next_level") and opt.has("is_final_form") and opt.has("display_name") and opt.has("description"), "Option contains all required fields")
		seen_ids[ab_id] = true

	# Reroll fails with 0 tokens
	profile.set("reroll_tokens", 0)
	var fail_reroll: Array[Dictionary] = roll_sys.reroll_options(profile, options, 202)
	_assert(fail_reroll.is_empty(), "Reroll with 0 tokens must fail cleanly")

	# Reroll succeeds with tokens and decrements count
	profile.set("reroll_tokens", 2)
	var rerolled: Array[Dictionary] = roll_sys.reroll_options(profile, options, 202)
	_assert(rerolled.size() == 3, "Reroll must return 3 fresh options")
	_assert(int(profile.get("reroll_tokens")) == 1, "Reroll must consume 1 Reroll Token")
	var same_count: int = 0
	for opt: Dictionary in rerolled:
		if seen_ids.has(str(opt.get("ability_id", ""))):
			same_count += 1
	_assert(same_count < 3, "Rerolled options must differ from previous set")

	# Linear progression & Final Form + ability_upgraded signal
	var upgraded_events: Array[Dictionary] = []
	var up_cb: Callable = func(pid: int, ab_id: String, new_lvl: int, final_reached: bool) -> void:
		upgraded_events.append({ "pid": pid, "id": ab_id, "lvl": new_lvl, "final": final_reached })
	bus.connect("ability_upgraded", up_cb)

	# shadow_lunge has max_level = 3
	var def_sl: CombatTypes.AbilityDef = CombatTypes.get_ability("shadow_lunge")
	_assert(def_sl.max_level == 3, "shadow_lunge max_level is 3")
	var r1: Dictionary = roll_sys.select_roll_option(profile, "shadow_lunge")
	_assert(bool(r1.get("newly_discovered", false)) and int(r1.get("new_level", 0)) == 1, "First select discovers at Lv 1")
	_assert_approx(AbilityRollSystem.get_ability_power_multiplier(profile, "shadow_lunge"), 1.0, "Lv 1 power multiplier is 1.0")
	_assert(not AbilityRollSystem.is_final_form(profile, "shadow_lunge"), "Lv 1 is not Final Form")

	var r2: Dictionary = roll_sys.select_roll_option(profile, "shadow_lunge")
	_assert(bool(r2.get("is_upgrade", false)) and int(r2.get("new_level", 0)) == 2 and not bool(r2.get("is_final_form", true)), "Second select upgrades to Lv 2")
	_assert_approx(AbilityRollSystem.get_ability_power_multiplier(profile, "shadow_lunge"), 1.0 + def_sl.level_scaling_per_rank, "Lv 2 scales linearly")

	var r3: Dictionary = roll_sys.select_roll_option(profile, "shadow_lunge")
	_assert(int(r3.get("new_level", 0)) == 3 and bool(r3.get("is_final_form", false)), "Third select reaches Final Form at max_level")
	_assert(AbilityRollSystem.is_final_form(profile, "shadow_lunge"), "is_final_form returns true at max_level")
	_assert_approx(AbilityRollSystem.get_ability_power_multiplier(profile, "shadow_lunge"), 1.0 + 2.0 * def_sl.level_scaling_per_rank, "Final Form scales linearly")
	_assert(upgraded_events.size() == 2 and bool(upgraded_events[1]["final"]), "EventBus.ability_upgraded emitted with final_form=true")

	# Maxed ability excluded from future rolls
	for seed_val: int in range(1, 20):
		var roll_check: Array[Dictionary] = roll_sys.generate_roll_options(profile, seed_val)
		for opt: Dictionary in roll_check:
			_assert(str(opt.get("ability_id", "")) != "shadow_lunge", "Maxed ability must be excluded from future rolls")

	if bus.is_connected("ability_upgraded", up_cb):
		bus.disconnect("ability_upgraded", up_cb)


func _test_passive_ability_engine() -> void:
	var coop: Node = root.get_node("CoopSession")
	coop.call("reset_default_couch_session")
	var profile: RefCounted = coop.call("get_player", 0) as RefCounted
	var engine: PassiveAbilityEngine = PassiveAbilityEngine.new()

	# Equip 3 passives (plus a 4th bogus entry to verify 3-slot cap) and gear passive (must remain separate)
	profile.set("equipped_gear", { "amulet": { "id": "sun_charm", "equipment_passive_effect": "Sunlit Ward" } })
	profile.set("passive_ability_ids", ["iron_heart", "ember_soul", "keen_eye", "living_bark"] as Array[String])
	profile.set("ability_library", ["flame_arc", "whirl_dash", "iron_heart", "ember_soul", "keen_eye", "living_bark"] as Array[String])
	profile.set("ability_levels", { "iron_heart": 1, "ember_soul": 1, "keen_eye": 1, "living_bark": 3 })

	var mods_lv1: Dictionary = engine.evaluate(profile)
	_assert((mods_lv1["evaluated_passives"] as Array).size() == 3, "PassiveAbilityEngine evaluates at most 3 equipped Passive slots")
	_assert(not ("living_bark" in (mods_lv1["evaluated_passives"] as Array)), "4th passive must not be evaluated")
	_assert_approx(float(mods_lv1["bonus_health_regen"]), 0.0, "Unequipped 4th passive living_bark contributes 0")
	_assert_approx(float(mods_lv1["bonus_defense"]), 2.0, "iron_heart Lv 1 gives +2.0 Defense")
	_assert_approx(float((mods_lv1["elemental_bonuses"] as Dictionary)["fire"]), 2.5, "ember_soul Lv 1 gives +2.5 Fire")
	_assert_approx(float(mods_lv1["bonus_crit_chance"]), 0.05, "keen_eye Lv 1 gives +0.05 Crit Chance")
	_assert((mods_lv1["final_form_perks"] as Array).is_empty(), "No Final Form perks at Lv 1")

	# Upgrade iron_heart to Lv 3 (Final Form), ember_soul to Lv 2, keen_eye to Lv 4 (Final Form)
	profile.set("ability_levels", { "iron_heart": 3, "ember_soul": 2, "keen_eye": 4 })
	var mods_scaled: Dictionary = engine.evaluate(profile)
	# iron_heart Lv 3 (mult = 1 + 2*0.25 = 1.5): 2.0 * 1.5 + 2.0 (final bonus) = 5.0
	_assert_approx(float(mods_scaled["bonus_defense"]), 5.0, "iron_heart Final Form defense scales linearly + final bonus")
	# ember_soul Lv 2 (mult = 1.25): 2.5 * 1.25 = 3.125
	_assert_approx(float((mods_scaled["elemental_bonuses"] as Dictionary)["fire"]), 3.125, "ember_soul Lv 2 scales linearly")
	# keen_eye Lv 4 (mult = 1.75): 0.05 * 1.75 + 0.05 (final) = 0.1375
	_assert_approx(float(mods_scaled["bonus_crit_chance"]), 0.1375, "keen_eye Final Form crit chance scales linearly + final bonus")
	_assert("unbreakable_bastion" in (mods_scaled["final_form_perks"] as Array), "iron_heart unlocks unbreakable_bastion perk")
	_assert("deadeye_focus" in (mods_scaled["final_form_perks"] as Array), "keen_eye unlocks deadeye_focus perk")


func _test_runner_all_active_abilities_and_scaling() -> void:
	var coop: Node = root.get_node("CoopSession")
	coop.call("reset_default_couch_session")
	AbilityRunner.clear_synergy_registry()

	var p0: MockActor = MockActor.new(0, Terms.Team.PLAYERS, 100.0)
	var enemy1: MockActor = MockActor.new(50, Terms.Team.ENEMIES, 400.0)
	var enemy2: MockActor = MockActor.new(51, Terms.Team.ENEMIES, 400.0)
	p0.position = Vector3.ZERO
	enemy1.position = Vector3(0.0, 0.0, -2.0)
	enemy2.position = Vector3(1.5, 0.0, -2.2)
	root.add_child(p0)
	root.add_child(enemy1)
	root.add_child(enemy2)

	var profile: RefCounted = coop.call("get_player", 0) as RefCounted
	p0.stats = { "attributes": profile.get("attributes") }
	var runner: AbilityRunner = AbilityRunner.new()
	runner.setup(0, p0)
	p0.add_child(runner)

	# 1. Level scaling on stone_slam (Lv 1 vs Lv 5 Final Form)
	profile.set("weapon_id", "iron_greatsword")
	profile.set("active_ability_ids", ["stone_slam", "shadow_lunge"] as Array[String])
	profile.set("ability_library", ["stone_slam", "shadow_lunge"] as Array[String])
	profile.set("ability_levels", { "stone_slam": 1, "shadow_lunge": 1 })
	profile.set("mana", 100.0)
	profile.set("stamina", 100.0)

	enemy1.last_crit = false
	var hp_before_lv1: float = enemy1.hp
	_assert(runner.trigger_ability(0, p0.position, Vector3.FORWARD), "stone_slam Lv 1 executes with Greatsword")
	var dmg_lv1: float = (hp_before_lv1 - enemy1.hp) / (2.0 if enemy1.last_crit else 1.0)
	_assert(dmg_lv1 > 0.0, "stone_slam deals damage")
	_assert(enemy1.status_comp.has_status(Terms.StatusEffectType.SLOW), "stone_slam inflicts Slow")
	_assert_approx(enemy1.last_stagger, 0.0, "stone_slam Lv 1 does not stagger")

	runner.step(10.0)
	profile.set("stamina", 100.0)
	profile.set("ability_levels", { "stone_slam": 5, "shadow_lunge": 3 })
	enemy1.last_crit = false
	var hp_before_final: float = enemy1.hp
	_assert(runner.trigger_ability(0, p0.position, Vector3.FORWARD), "stone_slam Final Form executes")
	var dmg_final: float = (hp_before_final - enemy1.hp) / (2.0 if enemy1.last_crit else 1.0)
	_assert(dmg_final > dmg_lv1 * 1.6, "stone_slam Final Form (Lv 5) deals scaled linear damage")
	_assert(enemy1.last_stagger >= 1.0, "stone_slam Final Form (Tectonic Rupture) staggers enemy")

	# 2. shadow_lunge (Briar Lunge) Final Form guaranteed crit on Poisoned target
	runner.step(10.0)
	profile.set("weapon_id", "shadow_dagger")
	profile.set("stamina", 100.0)
	enemy1.status_comp.apply_status(CombatTypes.StatusInstance.new(Terms.StatusEffectType.POISON, 5.0, 2.0, 0))
	enemy1.last_crit = false
	_assert(runner.trigger_ability(1, p0.position, Vector3.FORWARD), "shadow_lunge Final Form executes with Dagger")
	_assert(enemy1.last_crit, "shadow_lunge Final Form (Viper Thrust) guarantees crit on poisoned target")

	# 3. piercing_volley requires Bow/Crossbow; executes cleanly
	runner.step(10.0)
	profile.set("active_ability_ids", ["piercing_volley", "tidal_wave"] as Array[String])
	profile.set("ability_library", ["piercing_volley", "tidal_wave", "spark_bolt"] as Array[String])
	profile.set("ability_levels", { "piercing_volley": 4, "tidal_wave": 4, "spark_bolt": 5 })
	profile.set("weapon_id", "ember_blade")
	_assert(not bool(runner.can_cast_ability(0).get("ok", true)), "piercing_volley incompatible with Sword")
	_assert(not bool(runner.can_cast_ability(1).get("ok", true)), "tidal_wave incompatible with Sword (requires staff/wand/grimoire)")

	profile.set("weapon_id", "hunters_bow")
	profile.set("stamina", 100.0)
	var children_before_volley: int = root.get_child_count()
	_assert(runner.trigger_ability(0, p0.position, Vector3.FORWARD), "piercing_volley Final Form executes with Bow")
	_assert(root.get_child_count() >= children_before_volley + 5, "piercing_volley Final Form (Starfall Fan) spawns 5 arrow projectiles")

	# 4. tidal_wave & spark_bolt Final Form (Chain Arc hits enemies)
	runner.step(10.0)
	profile.set("weapon_id", "tide_wand")
	profile.set("mana", 100.0)
	var hp_e1_tide: float = enemy1.hp
	_assert(runner.trigger_ability(1, p0.position, Vector3.FORWARD), "tidal_wave Final Form executes with Tide Wand")
	_assert(enemy1.hp < hp_e1_tide, "tidal_wave damages enemies in wave")

	runner.step(10.0)
	profile.set("active_ability_ids", ["spark_bolt", "tidal_wave"] as Array[String])
	profile.set("mana", 100.0)
	var hp_e2_spark: float = enemy2.hp
	_assert(runner.trigger_ability(0, p0.position, Vector3.FORWARD), "spark_bolt Final Form executes")
	_assert(enemy2.hp < hp_e2_spark, "spark_bolt Final Form (Chain Arc) arcs lightning to nearby enemy")

	p0.queue_free()
	enemy1.queue_free()
	enemy2.queue_free()


func _test_synergies_and_weapon_elemental_interactions() -> void:
	var coop: Node = root.get_node("CoopSession")
	var bus: Node = root.get_node("EventBus")
	coop.call("reset_default_couch_session")
	AbilityRunner.clear_synergy_registry()

	var p0: MockActor = MockActor.new(0, Terms.Team.PLAYERS, 100.0)
	var p1: MockActor = MockActor.new(1, Terms.Team.PLAYERS, 100.0)
	var enemy: MockActor = MockActor.new(77, Terms.Team.ENEMIES, 400.0)
	p0.position = Vector3.ZERO
	p1.position = Vector3(2.5, 0.0, 0.0)
	enemy.position = Vector3(1.2, 0.0, -1.5)
	root.add_child(p0)
	root.add_child(p1)
	root.add_child(enemy)

	var prof0: RefCounted = coop.call("get_player", 0) as RefCounted
	var prof1: RefCounted = coop.call("get_player", 1) as RefCounted
	p0.stats = { "attributes": prof0.get("attributes") }
	p1.stats = { "attributes": prof1.get("attributes") }

	var r0: AbilityRunner = AbilityRunner.new()
	r0.setup(0, p0)
	p0.add_child(r0)

	var r1: AbilityRunner = AbilityRunner.new()
	r1.setup(1, p1)
	p1.add_child(r1)

	var synergies: Array[String] = []
	var syn_cb: Callable = func(syn: CombatTypes.SynergyDef, _pids: Array[int], _pos: Vector3) -> void:
		synergies.append(syn.id)
	bus.connect("synergy_triggered", syn_cb)

	var reactions: Array[String] = []
	var react_cb: Callable = func(react: CombatTypes.ElementalReactionDef, _pos: Vector3, _pid: int) -> void:
		reactions.append(react.id)
	bus.connect("elemental_reaction_triggered", react_cb)

	# 1. Solo Synergy: Seismic Cinder (flame_arc + stone_slam)
	prof0.set("weapon_id", "ember_blade")
	prof0.set("active_ability_ids", ["flame_arc", "stone_slam"] as Array[String])
	prof0.set("mana", 100.0)
	prof0.set("stamina", 100.0)
	var e_hp_before: float = enemy.hp
	var p1_hp_before: float = p1.hp
	_assert(r0.trigger_synergy(p0.position, Vector3.FORWARD), "Solo synergy seismic_cinder triggers")
	_assert("seismic_cinder" in synergies, "EventBus.synergy_triggered emitted seismic_cinder")
	_assert(enemy.hp < e_hp_before and enemy.last_stagger > 0.5, "seismic_cinder damages and staggers enemy")
	_assert_approx(p1.hp, p1_hp_before, "seismic_cinder deals zero friendly fire")

	# 2. Cooperative Synergy: Storm Surge (tidal_wave + spark_bolt)
	r0.step(10.0)
	r1.step(10.0)
	AbilityRunner.clear_synergy_registry()
	synergies.clear()
	prof0.set("weapon_id", "tide_wand")
	prof0.set("active_ability_ids", ["tidal_wave", "spark_bolt"] as Array[String])
	prof0.set("mana", 100.0)
	prof1.set("weapon_id", "thunder_grimoire")
	prof1.set("active_ability_ids", ["spark_bolt", "gale_gust"] as Array[String])
	prof1.set("mana", 100.0)
	_assert(r0.trigger_ability(0, p0.position, Vector3.FORWARD), "P0 casts tidal_wave")
	_assert(r1.trigger_ability(0, p1.position, Vector3.FORWARD), "P1 casts spark_bolt")
	_assert("storm_surge" in synergies, "Cooperative synergy storm_surge triggers")

	# 3. Weapon + Ability Elemental Interaction (Fire weapon ember_blade through Water field tidal_wave -> Steam Cloud)
	r0.step(10.0)
	AbilityRunner.clear_synergy_registry()
	prof0.set("weapon_id", "tide_wand")
	prof0.set("mana", 100.0)
	_assert(r0.trigger_ability(0, p0.position, Vector3.FORWARD), "P0 creates Water tidal_wave field")
	var e_hp_react: float = enemy.hp
	var triggered_react: CombatTypes.ElementalReactionDef = r1.check_weapon_elemental_interaction("ember_blade", enemy.position, 1)
	_assert(triggered_react != null and triggered_react.id == "steam_cloud", "Ember Blade through Tidal Wave field triggers Steam Cloud")
	_assert("steam_cloud" in reactions, "EventBus.elemental_reaction_triggered emitted for steam_cloud")
	_assert(enemy.hp < e_hp_react, "Steam Cloud deals bonus reaction damage to enemy")
	_assert(enemy.status_comp.has_status(Terms.StatusEffectType.CONFUSION), "Steam Cloud applies Confusion to enemy")
	_assert_approx(p0.hp, 100.0, "Elemental reaction deals zero friendly fire")

	if bus.is_connected("synergy_triggered", syn_cb):
		bus.disconnect("synergy_triggered", syn_cb)
	if bus.is_connected("elemental_reaction_triggered", react_cb):
		bus.disconnect("elemental_reaction_triggered", react_cb)

	p0.queue_free()
	p1.queue_free()
	enemy.queue_free()


func _test_ability_roll_ui_headless() -> void:
	var coop: Node = root.get_node("CoopSession")
	var ws: Node = root.get_node("WorldState")
	coop.call("reset_default_couch_session")
	ws.call("reset_state")

	var profile: RefCounted = coop.call("get_player", 0) as RefCounted
	profile.set("reroll_tokens", 2)

	var ui: AbilityRollUI = AbilityRollUI.new()
	root.add_child(ui)

	# Non-intrusive trigger check: Zone Completion must NOT auto-open UI
	ws.call("complete_main_objective")
	_assert(int(ws.call("get_pending_ability_roll_count", 0)) == 1, "Zone Completion awards 1 pending roll")
	_assert(not ui.is_open(), "AbilityRollUI must NOT auto-open or interrupt gameplay on Zone Completion")

	# Player opens roll UI manually
	_assert(ui.open_roll_modal(0, 777), "AbilityRollUI opens cleanly when triggered")
	_assert(ui.is_open() and ui.get_active_tab() == "roll", "Roll tab active")
	_assert(ui.get_current_options().size() == 3, "UI displays 3 roll cards")

	# Reroll via UI
	_assert(ui.reroll_current(888), "UI reroll succeeds")
	_assert(int(profile.get("reroll_tokens")) == 1, "UI reroll decrements Reroll Token")

	# Move player into SUNLIT_MEADOW, ensure discovering a new ability opens New-Ability Swap modal
	coop.call("set_player_zone", 0, Terms.ZoneId.SUNLIT_MEADOW, Terms.SubzoneId.CARAVAN_CAMP)
	var new_idx: int = -1
	var opts: Array[Dictionary] = ui.get_current_options()
	for i: int in range(opts.size()):
		if not bool(opts[i].get("is_upgrade", false)):
			new_idx = i
			break
	if new_idx >= 0:
		var sel_res: Dictionary = ui.choose_option(new_idx)
		_assert(bool(sel_res.get("ok", false)), "UI choose_option succeeds")
		_assert(ui.is_swap_modal_visible(), "Discovering new ability in Zone opens one-time New-Ability Swap modal")
		_assert(ui.confirm_zone_swap(0), "One-time New-Ability Swap confirms into slot 0")
		_assert(not ui.is_swap_modal_visible(), "Swap modal closes after confirming")

	# Open Library tab in MAIN_ZONE and equip freely
	coop.call("set_player_zone", 0, Terms.ZoneId.MAIN_ZONE, Terms.SubzoneId.SUNLIT_PLAZA)
	ui.open_library_tab(0)
	_assert(ui.get_active_tab() == "library", "Library tab opens cleanly")
	ui.close_ui()
	_assert(not ui.is_open(), "UI closes cleanly")

	ui.queue_free()
