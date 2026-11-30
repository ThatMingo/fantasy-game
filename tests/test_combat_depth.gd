extends SceneTree
## Headless automated test suite for Step (a): Combat Depth.
## Run with:
##   HOME=/tmp/godot_home /Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script res://tests/test_combat_depth.gd

var _failures: Array[String] = []

var _PlayerCharacterScript: GDScript = null
var _EnemyBaseScript: GDScript = null
var _EncounterManagerScript: GDScript = null
var _ElementalInteractionsScript: GDScript = null


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)
		push_error("ASSERT FAILED: " + msg)


func _assert_approx(a: float, b: float, msg: String, eps: float = 0.02) -> void:
	if absf(a - b) > eps:
		_failures.append("%s (got %.4f, expected %.4f)" % [msg, a, b])
		push_error("ASSERT FAILED: %s (got %.4f, expected %.4f)" % [msg, a, b])


func _initialize() -> void:
	call_deferred("_run_all_tests")


func _run_all_tests() -> void:
	_PlayerCharacterScript = load("res://scripts/entities/player_character.gd") as GDScript
	_EnemyBaseScript = load("res://scripts/entities/enemy_base.gd") as GDScript
	_EncounterManagerScript = load("res://scripts/combat/encounter_manager.gd") as GDScript
	_ElementalInteractionsScript = load("res://scripts/combat/elemental_interactions.gd") as GDScript

	_assert(_PlayerCharacterScript != null and _PlayerCharacterScript.can_instantiate(), "PlayerCharacter loads cleanly")
	_assert(_EnemyBaseScript != null and _EnemyBaseScript.can_instantiate(), "EnemyBase loads cleanly")
	_assert(_EncounterManagerScript != null and _EncounterManagerScript.can_instantiate(), "EncounterManager loads cleanly")
	_assert(_ElementalInteractionsScript != null and _ElementalInteractionsScript.can_instantiate(), "ElementalInteractions loads cleanly")

	var coop: Node = root.get_node("CoopSession")
	var world_state: Node = root.get_node("WorldState")
	var bus: Node = root.get_node("EventBus")

	coop.call("reset_default_couch_session")
	world_state.call("reset_state")
	_ElementalInteractionsScript.call("clear_all")

	var test_root: Node3D = Node3D.new()
	test_root.name = "CombatDepthTestRoot"
	root.add_child(test_root)

	# Flat floor on LAYER_WORLD for physics bodies
	var floor_body: StaticBody3D = StaticBody3D.new()
	floor_body.collision_layer = Terms.LAYER_WORLD
	floor_body.collision_mask = 0
	var floor_col: CollisionShape3D = CollisionShape3D.new()
	var floor_box: BoxShape3D = BoxShape3D.new()
	floor_box.size = Vector3(140.0, 1.0, 140.0)
	floor_col.shape = floor_box
	floor_col.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(floor_col)
	test_root.add_child(floor_body)

	await _test_all_weapon_categories_and_heavy_attack(test_root)
	await _test_health_regeneration(test_root)
	_test_elemental_interactions(test_root, bus)
	_test_confusion_behavior(test_root)
	_test_enemy_archetypes_elites_and_boss(test_root)
	_test_encounter_manager_and_respawning(test_root, world_state)

	_ElementalInteractionsScript.call("clear_all")
	coop.call("reset_default_couch_session")
	world_state.call("reset_state")

	if _failures.is_empty():
		print("TEST_COMBAT_DEPTH_PASS")
		quit(0)
	else:
		printerr("TEST_COMBAT_DEPTH_FAIL (%d failures):" % _failures.size())
		for f: String in _failures:
			printerr("  - " + f)
		quit(1)


func _make_player(parent: Node3D, p_id: int, pos: Vector3) -> CharacterBody3D:
	var p: CharacterBody3D = _PlayerCharacterScript.new() as CharacterBody3D
	p.set("player_id", p_id)
	p.set("auto_read_input", false)
	p.position = pos
	parent.add_child(p)
	p.call("setup", p_id)

	var hb: Hurtbox = Hurtbox.new()
	hb.name = "Hurtbox"
	p.add_child(hb)
	hb.set_owner_actor(p)

	var sc: StatusComponent = StatusComponent.new()
	sc.name = "StatusComponent"
	p.add_child(sc)
	sc.set_owner_actor(p)
	return p


func _make_enemy(
	parent: Node3D,
	e_type: String,
	e_id: String,
	pos: Vector3,
	is_elite: bool = false
) -> CharacterBody3D:
	var en: CharacterBody3D = _EnemyBaseScript.new() as CharacterBody3D
	en.set("enemy_type", e_type)
	en.set("enemy_id", e_id)
	en.set("is_elite", is_elite)
	en.position = pos
	parent.add_child(en)
	en.call("configure", e_type, e_id, false, is_elite)

	var hb: Hurtbox = Hurtbox.new()
	hb.name = "Hurtbox"
	en.add_child(hb)
	hb.set_owner_actor(en)

	var sc: StatusComponent = StatusComponent.new()
	sc.name = "StatusComponent"
	en.add_child(sc)
	sc.set_owner_actor(en)
	return en


func _test_all_weapon_categories_and_heavy_attack(test_root: Node3D) -> void:
	var all_weapons: Array[CombatTypes.WeaponDef] = CombatTypes.get_all_weapons()
	var seen_cats: Dictionary = {}
	var rep_weapon_by_cat: Dictionary = {}
	for w: CombatTypes.WeaponDef in all_weapons:
		seen_cats[int(w.weapon_category)] = true
		if not rep_weapon_by_cat.has(int(w.weapon_category)):
			rep_weapon_by_cat[int(w.weapon_category)] = w

	_assert(seen_cats.size() == 9, "All 9 WeaponCategory enum values must exist in CombatTypes.get_all_weapons()")
	for cat_val: int in Terms.WeaponCategory.values():
		_assert(seen_cats.has(cat_val), "Missing WeaponCategory: " + Terms.weapon_category_name(cat_val as Terms.WeaponCategory))

	var player: CharacterBody3D = _make_player(test_root, 0, Vector3(0.0, 0.1, 0.0))
	var visual_signatures: Dictionary = {}
	for cat_val: int in Terms.WeaponCategory.values():
		var w: CombatTypes.WeaponDef = rep_weapon_by_cat[cat_val] as CombatTypes.WeaponDef
		player.call("set_weapon", w.id)
		var cat_name: String = Terms.weapon_category_name(cat_val as Terms.WeaponCategory)
		var vis: Node3D = player.get("visual") as Node3D
		_assert(str(vis.call("get_weapon_category_name")) == cat_name, "AnimalVisual category matches " + cat_name)
		var w_root: Node3D = vis.get("weapon_root") as Node3D
		var cat_node: Node = w_root.get_node_or_null("WeaponCategory_" + cat_name) if w_root != null else null
		_assert(cat_node != null and cat_node.get_child_count() >= 2, "Distinct 3D model built for " + cat_name)
		if cat_node != null:
			visual_signatures[cat_node.name] = true
	_assert(visual_signatures.size() == 9, "All 9 WeaponCategory models must be distinct")

	# Sprint consumes 0 Stamina; Heavy Attack consumes weapon_def.heavy_stamina_cost, staggers & knocks back
	player.call("set_weapon", "iron_greatsword")
	var gs_def: CombatTypes.WeaponDef = CombatTypes.get_weapon("iron_greatsword")
	var prof: RefCounted = player.get("profile") as RefCounted
	prof.set("stamina", prof.call("get_effective_max_stamina"))
	var stam_before_sprint: float = float(prof.get("stamina"))
	var sprint_frame: PlayerInputFrame = PlayerInputFrame.new()
	sprint_frame.move_axis = Vector2(0.0, -1.0)
	sprint_frame.sprint_active = true
	for _i: int in range(10):
		player.call("apply_input_frame", sprint_frame, 1.0 / 60.0)
	_assert_approx(float(prof.get("stamina")), stam_before_sprint, "Sprint must consume 0 Stamina")

	# Spawn target enemy in front of player
	var target: CharacterBody3D = _make_enemy(test_root, "stone_badger", "heavy_test_badger", player.global_position + Vector3(0.0, 0.0, -1.8))
	var target_hp_before: float = float(target.get("hp"))
	var stam_before_heavy: float = float(prof.get("stamina"))
	var heavy_fired: Array[bool] = [false]
	player.connect("heavy_attack_triggered", func(_p: Node3D, w_def: CombatTypes.WeaponDef, _o: Vector3, _f: Vector3) -> void:
		if w_def != null and w_def.id == "iron_greatsword":
			heavy_fired[0] = true
	)
	var ok_heavy: bool = bool(player.call("heavy_attack", player.global_position + Vector3(0.0, 0.7, 0.0), Vector3(0.0, 0.0, -1.0)))
	_assert(ok_heavy and heavy_fired[0], "Heavy attack triggers cleanly with sufficient Stamina")
	_assert_approx(float(prof.get("stamina")), stam_before_heavy - gs_def.heavy_stamina_cost, "Heavy attack consumes weapon_def.heavy_stamina_cost")
	_assert(float(target.get("hp")) < target_hp_before, "Heavy attack damages enemy in reach")
	_assert(bool(target.call("is_staggered")), "Heavy attack inflicts heavy stagger on hit enemy")
	var kb_vel: Vector3 = target.get("_knockback_velocity") as Vector3
	_assert(kb_vel.length() > 3.0, "Heavy attack applies knockback impulse")

	# Hold-attack input path also triggers heavy attack
	await create_timer(0.01).timeout
	player.set("_attack_cooldown_timer", 0.0)
	prof.set("stamina", prof.call("get_effective_max_stamina"))
	heavy_fired[0] = false
	var hold_frame: PlayerInputFrame = PlayerInputFrame.new()
	hold_frame.attack_pressed = true
	for _i: int in range(30):
		player.call("apply_input_frame", hold_frame, 0.02)
	_assert(heavy_fired[0], "Holding attack input past threshold triggers heavy attack")

	target.queue_free()
	player.queue_free()


func _test_health_regeneration(test_root: Node3D) -> void:
	var p: CharacterBody3D = _make_player(test_root, 0, Vector3(-8.0, 0.1, 0.0))
	var prof: RefCounted = p.get("profile") as RefCounted
	prof.set("health_regen_per_sec", 2.0)
	prof.set("hp", 40.0)
	prof.set("is_downed", false)

	# Base regen via _physics_process
	p.call("_physics_process", 2.0)
	_assert_approx(float(prof.get("hp")), 44.0, "Health regen heals wounded alive player at profile.health_regen_per_sec")

	# Scales with gear + passive bonus (living_bark)
	prof.set("passive_ability_ids", ["living_bark"] as Array[String])
	var ab_lvls: Dictionary = prof.get("ability_levels") as Dictionary
	ab_lvls["living_bark"] = 2
	var gear: Dictionary = prof.get("equipped_gear") as Dictionary
	gear["amulet"] = { "id": "moss_amulet", "health_regen": 1.4 }
	var hp_before_scaled: float = float(prof.get("hp"))
	p.call("_physics_process", 1.0)
	var gained_scaled: float = float(prof.get("hp")) - hp_before_scaled
	_assert(gained_scaled >= 4.9, "Health regen scales with gear and Living Bark passive bonus (gained %.2f)" % gained_scaled)

	# Does NOT heal when downed
	prof.set("hp", 0.0)
	prof.set("is_downed", true)
	p.call("_physics_process", 3.0)
	_assert_approx(float(prof.get("hp")), 0.0, "Health regen does NOT heal when player is downed")

	prof.set("is_downed", false)
	prof.set("hp", float(prof.call("get_effective_max_hp")))
	p.queue_free()
	await process_frame


func _test_elemental_interactions(test_root: Node3D, bus: Node) -> void:
	# Poison strictly StatusEffectType, NOT DamageType
	for dt: int in Terms.DamageType.values():
		var dt_name: String = Terms.damage_type_name(dt as Terms.DamageType).to_lower()
		_assert(dt_name != "poison", "Poison must NOT be a DamageType")
	_assert("poison" in Terms.status_effect_name(Terms.StatusEffectType.POISON).to_lower(), "Poison must be a StatusEffectType")

	var triggered_ids: Array[String] = []
	var cb: Callable = func(reaction: CombatTypes.ElementalReactionDef, _pos: Vector3, _pid: int) -> void:
		if reaction != null:
			triggered_ids.append(reaction.id)
	bus.connect("elemental_reaction_triggered", cb)

	var en_main: CharacterBody3D = _make_enemy(test_root, "stone_badger", "elem_target_main", Vector3(10.0, 0.1, 0.0))
	en_main.set("max_hp", 800.0)
	en_main.set("hp", 800.0)
	var en_chain: CharacterBody3D = _make_enemy(test_root, "bramble_slime", "elem_target_chain", Vector3(12.2, 0.1, 0.0))
	en_chain.set("max_hp", 200.0)
	en_chain.set("hp", 200.0)

	var pairs: Array[Array] = [
		[Terms.DamageType.FIRE, Terms.DamageType.WATER, "steam_cloud"],
		[Terms.DamageType.WATER, Terms.DamageType.LIGHTNING, "electro_surge"],
		[Terms.DamageType.WATER, Terms.DamageType.ICE, "shatter_freeze"],
		[Terms.DamageType.FIRE, Terms.DamageType.WIND, "flare_surge"],
		[Terms.DamageType.EARTH, Terms.DamageType.FIRE, "molten_crust"],
		[Terms.DamageType.ICE, Terms.DamageType.EARTH, "brittle_shatter"],
	]

	for pair: Array in pairs:
		_ElementalInteractionsScript.call("clear_all")
		var elem_a: Terms.DamageType = pair[0] as Terms.DamageType
		var elem_b: Terms.DamageType = pair[1] as Terms.DamageType
		var expected_id: String = str(pair[2])

		var hp_chain_before: float = float(en_chain.get("hp"))
		var r1: CombatTypes.ElementalReactionDef = _ElementalInteractionsScript.call("apply_elemental_hit", en_main, elem_a, 0) as CombatTypes.ElementalReactionDef
		_assert(r1 == null, "First element primes target without triggering reaction yet")
		_assert(int(_ElementalInteractionsScript.call("get_actor_prime", en_main)) == int(elem_a), "Active prime recorded for " + expected_id)

		var r2: CombatTypes.ElementalReactionDef = _ElementalInteractionsScript.call("apply_elemental_hit", en_main, elem_b, 0) as CombatTypes.ElementalReactionDef
		_assert(r2 != null and r2.id == expected_id, "Combining elements triggers " + expected_id)
		_assert(expected_id in triggered_ids, "EventBus.elemental_reaction_triggered emitted for " + expected_id)

		if expected_id == "steam_cloud":
			var sc: StatusComponent = en_main.get_node("StatusComponent") as StatusComponent
			_assert(sc.has_status(Terms.StatusEffectType.SLOW), "Steam Cloud applies brief SLOW")
		elif expected_id == "electro_surge":
			_assert(float(en_chain.get("hp")) < hp_chain_before, "Electro-Surge chains lightning bonus damage to nearby enemy")
		elif expected_id == "shatter_freeze":
			var sc2: StatusComponent = en_main.get_node("StatusComponent") as StatusComponent
			_assert(sc2.has_status(Terms.StatusEffectType.SLOW), "Shatter Freeze applies heavy SLOW")
		elif expected_id == "flare_surge":
			_assert(float(en_chain.get("hp")) < hp_chain_before, "Flare Surge spreads AoE fire damage to nearby enemy")

	# Prime expiry after 4.0s window
	_ElementalInteractionsScript.call("clear_all")
	triggered_ids.clear()
	_ElementalInteractionsScript.call("apply_elemental_hit", en_main, Terms.DamageType.FIRE, 0)
	_ElementalInteractionsScript.call("advance_clock_for_test", 4.5)
	_assert(int(_ElementalInteractionsScript.call("get_actor_prime", en_main)) == -1, "Elemental prime expires after 4.0s window")
	var expired_res: CombatTypes.ElementalReactionDef = _ElementalInteractionsScript.call("apply_elemental_hit", en_main, Terms.DamageType.WATER, 0) as CombatTypes.ElementalReactionDef
	_assert(expired_res == null and triggered_ids.is_empty(), "Expired prime must not trigger reaction")

	bus.disconnect("elemental_reaction_triggered", cb)
	en_main.queue_free()
	en_chain.queue_free()


func _test_confusion_behavior(test_root: Node3D) -> void:
	# Player Confusion reverses movement direction and clears on expiry
	var p: CharacterBody3D = _make_player(test_root, 0, Vector3(-16.0, 0.1, 0.0))
	var p_sc: StatusComponent = p.get_node("StatusComponent") as StatusComponent
	var normal_frame: PlayerInputFrame = PlayerInputFrame.new()
	normal_frame.move_axis = Vector2(1.0, 0.0)

	var x_before_normal: float = p.global_position.x
	for _i: int in range(10):
		p.call("apply_input_frame", normal_frame, 1.0 / 60.0)
	var normal_dx: float = p.global_position.x - x_before_normal
	_assert(normal_dx > 0.1, "Normal movement with +X input moves in +X/+right camera dir")

	p_sc.apply_status(CombatTypes.StatusInstance.new(Terms.StatusEffectType.CONFUSION, 1.0, 1.0, 1))
	_assert(bool(p.call("is_confused")), "PlayerCharacter enters confused state")
	p.velocity = Vector3.ZERO
	var x_before_conf: float = p.global_position.x
	for _i: int in range(10):
		p.call("apply_input_frame", normal_frame, 1.0 / 60.0)
	var conf_dx: float = p.global_position.x - x_before_conf
	_assert(conf_dx < -0.1, "Confused player movement reverses input direction")

	p_sc.step(1.2)
	_assert(not bool(p.call("is_confused")), "Player Confusion clears on expiry")

	# Enemy Confusion disrupts AI targeting & movement and clears on expiry
	var en: CharacterBody3D = _make_enemy(test_root, "thorn_boar", "confused_boar", Vector3(-16.0, 0.1, -6.0))
	var en_sc: StatusComponent = en.get_node("StatusComponent") as StatusComponent
	en_sc.apply_status(CombatTypes.StatusInstance.new(Terms.StatusEffectType.CONFUSION, 1.0, 1.0, 0))
	_assert(bool(en.call("is_confused")), "EnemyBase enters confused state")
	for _i: int in range(8):
		en.call("step_ai", 0.05)
	_assert(int(en.get("ai_state")) != 2, "Confused enemy does not lock into targeted attack windup")
	en_sc.step(1.2)
	_assert(not bool(en.call("is_confused")), "Enemy Confusion clears on expiry")

	p.queue_free()
	en.queue_free()


func _test_enemy_archetypes_elites_and_boss(test_root: Node3D) -> void:
	var expected_types: Array[String] = [
		"bramble_slime",
		"bandit_ferret",
		"thorn_boar",
		"moss_archer",
		"stone_badger",
		"briar_warden",
	]
	for e_type: String in expected_types:
		var en: CharacterBody3D = _make_enemy(test_root, e_type, "arch_" + e_type, Vector3(20.0, 0.1, 0.0))
		_assert(float(en.get("max_hp")) > 0.0 and float(en.get("attack_damage")) > 0.0, "Archetype %s configured properly" % e_type)
		if e_type == "moss_archer":
			var volley_count: Array[int] = [0]
			en.connect("enemy_attack_triggered", func(_n: Node3D, data: Dictionary, _o: Vector3, _f: Vector3) -> void:
				if str(data.get("attack_id", "")) == "moss_volley":
					volley_count[0] += 1
			)
			en.call("_execute_attack")
			_assert(volley_count[0] == 3, "Moss Archer fires 3-shot ranged volley")
		elif e_type == "stone_badger":
			_assert(float(en.get("defense_stat")) >= 4.0, "Stone Badger is armored with high Defense")
		en.queue_free()

	# Elite modifier: higher HP/damage & golden crown + aura
	var norm_boar: CharacterBody3D = _make_enemy(test_root, "thorn_boar", "norm_boar_check", Vector3(22.0, 0.1, 0.0), false)
	var elite_boar: CharacterBody3D = _make_enemy(test_root, "thorn_boar", "elite_boar_check", Vector3(24.0, 0.1, 0.0), true)
	_assert(float(elite_boar.get("max_hp")) > float(norm_boar.get("max_hp")) * 1.4, "Elite enemy has higher max HP")
	_assert(float(elite_boar.get("attack_damage")) > float(norm_boar.get("attack_damage")) * 1.2, "Elite enemy has higher attack damage")
	var elite_vis: Node3D = elite_boar.get("visual") as Node3D
	var head_piv: Node3D = elite_vis.get("head_pivot") as Node3D
	var root_piv: Node3D = elite_vis.get("root_pivot") as Node3D
	_assert(head_piv.get_node_or_null("EliteCrown") != null, "Elite enemy displays golden low-poly crown")
	_assert(root_piv.get_node_or_null("EliteAuraRing") != null, "Elite enemy displays golden aura ring")
	norm_boar.queue_free()
	elite_boar.queue_free()

	# Briar Warden Phase 2 at <= 50% HP triggers sweeping shockwave & reinforcement wave
	var warden: CharacterBody3D = _make_enemy(test_root, "briar_warden", "phase_test_warden", Vector3(26.0, 0.1, 0.0), true)
	var phase2_state: Dictionary = { "phase": 1, "shockwave": false, "waves": 0 }
	warden.connect("boss_phase_changed", func(_n: Node3D, p_num: int) -> void:
		phase2_state["phase"] = p_num
	)
	warden.connect("enemy_attack_triggered", func(_n: Node3D, data: Dictionary, _o: Vector3, _f: Vector3) -> void:
		if str(data.get("attack_id", "")) == "warden_phase2_shockwave":
			phase2_state["shockwave"] = true
	)
	warden.connect("reinforcement_wave_requested", func(_n: Node3D, specs: Array) -> void:
		phase2_state["waves"] = specs.size()
	)
	var dmg_res: CombatTypes.DamageResult = CombatTypes.DamageResult.new()
	dmg_res.final_amount = float(warden.get("max_hp")) * 0.55
	var dmg_pkt: CombatTypes.DamagePacket = CombatTypes.DamagePacket.new()
	dmg_pkt.attacker_id = 0
	dmg_pkt.attacker_team = Terms.Team.PLAYERS
	dmg_pkt.damage_type = Terms.DamageType.PHYSICAL
	warden.call("apply_damage_result", dmg_res, dmg_pkt)

	_assert(int(phase2_state["phase"]) == 2 and int(warden.get("boss_phase")) == 2, "Briar Warden enters Phase 2 at <= 50% HP")
	_assert(bool(phase2_state["shockwave"]), "Briar Warden Phase 2 unleashes sweeping shockwave")
	_assert(int(phase2_state["waves"]) >= 2, "Briar Warden Phase 2 requests reinforcement wave")
	warden.queue_free()


func _test_encounter_manager_and_respawning(test_root: Node3D, world_state: Node) -> void:
	world_state.call("reset_state")
	var mgr: Node = _EncounterManagerScript.new() as Node
	mgr.name = "EncounterManager"
	test_root.add_child(mgr)
	mgr.call("set_spawn_parent", test_root)

	# 1. Regular encounter + Zone leave/return respawning
	var reg_specs: Array[Dictionary] = [
		{ "id": "reg_slime_a", "enemy_type": "bramble_slime", "position": Vector3(30.0, 0.1, 0.0) },
		{ "id": "reg_ferret_b", "enemy_type": "bandit_ferret", "position": Vector3(32.0, 0.1, 0.0) },
	]
	var reg_enemies: Array = mgr.call("spawn_regular_encounter", "meadow_pack", Terms.ZoneId.SUNLIT_MEADOW, reg_specs) as Array
	_assert(reg_enemies.size() == 2, "Regular encounter spawns 2 enemies")

	# Defeat reg_slime_a -> stays dead during SAME visit
	var lethal_res: CombatTypes.DamageResult = CombatTypes.DamageResult.new()
	lethal_res.final_amount = 999.0
	var lethal_pkt: CombatTypes.DamagePacket = CombatTypes.DamagePacket.new()
	lethal_pkt.attacker_id = 0
	lethal_pkt.attacker_team = Terms.Team.PLAYERS
	(reg_enemies[0] as Node).call("apply_damage_result", lethal_res, lethal_pkt)

	var same_visit_respawn: Array = mgr.call("respawn_zone_encounters", Terms.ZoneId.SUNLIT_MEADOW) as Array
	_assert(same_visit_respawn.is_empty(), "Defeated regular enemy must NOT respawn during the same Zone visit")

	# Leave Zone & return -> reg_slime_a respawns!
	var reenter_enemies: Array = mgr.call("on_zone_left_and_reentered", Terms.ZoneId.SUNLIT_MEADOW) as Array
	var found_slime_again: bool = false
	for en: Variant in reenter_enemies:
		if str((en as Node).get("enemy_id")) == "reg_slime_a":
			found_slime_again = true
	_assert(found_slime_again, "Defeated regular enemy respawns cleanly on Zone leave + return")

	# 2. Story boss vs Repeatable boss + Phase 2 reinforcement wave mid-fight
	var story_boss: Node = mgr.call("spawn_boss_encounter", "story_briar_warden", "briar_warden", Terms.ZoneId.SUNLIT_MEADOW, Vector3(36.0, 0.1, 4.0), true, true) as Node
	var repeat_boss: Node = mgr.call("spawn_boss_encounter", "repeat_stone_warden", "stone_badger", Terms.ZoneId.SUNLIT_MEADOW, Vector3(38.0, 0.1, -4.0), false, true) as Node

	# Drop story boss below 50% HP first -> EncounterManager spawns reinforcement wave mid-fight!
	var half_res: CombatTypes.DamageResult = CombatTypes.DamageResult.new()
	half_res.final_amount = float(story_boss.get("max_hp")) * 0.55
	story_boss.call("apply_damage_result", half_res, lethal_pkt)
	var active_reinf: Array = mgr.call("get_active_reinforcements") as Array
	_assert(active_reinf.size() >= 2, "Boss Phase 2 spawns reinforcement wave mid-battle")
	for reinf: Variant in active_reinf:
		_assert(bool((reinf as Node).get("is_reinforcement")), "Reinforcement wave enemies marked is_reinforcement=true (not respawning)")

	# Defeat both bosses
	story_boss.call("apply_damage_result", lethal_res, lethal_pkt)
	repeat_boss.call("apply_damage_result", lethal_res, lethal_pkt)
	_assert(bool(world_state.call("is_story_boss_defeated", "story_briar_warden")), "Story boss marked permanently defeated")
	_assert(not bool(world_state.call("is_story_boss_defeated", "repeat_stone_warden")), "Repeatable boss NOT marked as permanent story defeat")

	# Leave Zone & return -> story boss stays dead, repeatable boss respawns, reinforcements do NOT respawn!
	var post_boss_reenter: Array = mgr.call("on_zone_left_and_reentered", Terms.ZoneId.SUNLIT_MEADOW) as Array
	var story_respawned: bool = false
	var repeat_respawned: bool = false
	for en: Variant in post_boss_reenter:
		var eid: String = str((en as Node).get("enemy_id"))
		if eid == "story_briar_warden":
			story_respawned = true
		elif eid == "repeat_stone_warden":
			repeat_respawned = true
	_assert(not story_respawned, "Story-specific boss remains permanently defeated on Zone leave + return")
	_assert(repeat_respawned, "Repeatable boss respawns cleanly on Zone leave + return")
	_assert((mgr.call("get_active_reinforcements") as Array).is_empty(), "Mid-battle reinforcement wave does NOT respawn on Zone return")

	# 3. Large encounter
	var large_pack: Array = mgr.call("spawn_large_encounter", "large_meadow_ambush", Terms.ZoneId.SUNLIT_MEADOW, Vector3(44.0, 0.1, 0.0), 6, true) as Array
	_assert(large_pack.size() == 6, "Large encounter spawns 6 enemies")

	# 4. Environmental hazards (bramble_patch + arcane_crystal)
	var test_player: CharacterBody3D = _make_player(test_root, 1, Vector3(52.0, 0.1, 0.0))
	var tp_prof: RefCounted = test_player.get("profile") as RefCounted
	tp_prof.set("hp", 100.0)
	var thorns: Node3D = mgr.call("spawn_environmental_hazard", "test_bramble_patch", "bramble_patch", Vector3(52.0, 0.0, 0.0), 2.8, Terms.ZoneId.SUNLIT_MEADOW) as Node3D
	var hp_before_hazard: float = float(tp_prof.get("hp"))
	thorns.call("step", 1.1)
	_assert(float(tp_prof.get("hp")) < hp_before_hazard, "Bramble thorn hazard damages actor standing inside")

	var crystal: Node3D = mgr.call("spawn_environmental_hazard", "test_arcane_crystal", "arcane_crystal", Vector3(58.0, 0.0, 0.0), 2.6, Terms.ZoneId.SUNLIT_MEADOW) as Node3D
	var crystal_reacted: Array[bool] = [false]
	crystal.connect("hazard_reacted", func(_hid: String, _r: CombatTypes.ElementalReactionDef) -> void:
		crystal_reacted[0] = true
	)
	var water_hit_res: CombatTypes.DamageResult = CombatTypes.DamageResult.new()
	water_hit_res.final_amount = 10.0
	var water_hit_pkt: CombatTypes.DamagePacket = CombatTypes.DamagePacket.new()
	water_hit_pkt.attacker_id = 0
	water_hit_pkt.attacker_team = Terms.Team.PLAYERS
	water_hit_pkt.damage_type = Terms.DamageType.WATER
	crystal.call("apply_damage_result", water_hit_res, water_hit_pkt)
	_assert(crystal_reacted[0], "Arcane lightning crystal reacts with player Water element (Electro-Surge)")

	test_player.queue_free()
