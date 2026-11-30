extends SceneTree
## Standalone headless verification suite for entities, movement, dodge/sprint,
## block/parry, potions, downed/revive, enemies, NPCs, and interactables.

var _failures: Array[String] = []
var _party_wiped_count: int = 0


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)
		push_error("ASSERT FAILED: " + msg)


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var coop_session: Node = root.get_node("CoopSession")
	var world_state: Node = root.get_node("WorldState")
	var event_bus: Node = root.get_node("EventBus")

	coop_session.call("reset_default_couch_session")
	world_state.call("reset_state")

	event_bus.connect("party_wiped", func(_pos: Vector3) -> void:
		_party_wiped_count += 1
	)

	var AnimalVisualScript: GDScript = load("res://scripts/entities/animal_visual.gd") as GDScript
	var PlayerCharacterScript: GDScript = load("res://scripts/entities/player_character.gd") as GDScript
	var EnemyBaseScript: GDScript = load("res://scripts/entities/enemy_base.gd") as GDScript
	var NPCCharacterScript: GDScript = load("res://scripts/entities/npc_character.gd") as GDScript
	var InteractableScript: GDScript = load("res://scripts/entities/interactable.gd") as GDScript

	_assert(AnimalVisualScript != null and AnimalVisualScript.can_instantiate(), "AnimalVisual loads cleanly")
	_assert(PlayerCharacterScript != null and PlayerCharacterScript.can_instantiate(), "PlayerCharacter loads cleanly")
	_assert(EnemyBaseScript != null and EnemyBaseScript.can_instantiate(), "EnemyBase loads cleanly")
	_assert(NPCCharacterScript != null and NPCCharacterScript.can_instantiate(), "NPCCharacter loads cleanly")
	_assert(InteractableScript != null and InteractableScript.can_instantiate(), "Interactable loads cleanly")

	var test_root: Node3D = Node3D.new()
	test_root.name = "TestRoot"
	root.add_child(test_root)

	# Build a flat floor on LAYER_WORLD so CharacterBody3D physics works
	var floor_body: StaticBody3D = StaticBody3D.new()
	floor_body.collision_layer = Terms.LAYER_WORLD
	floor_body.collision_mask = 0
	var floor_col: CollisionShape3D = CollisionShape3D.new()
	var floor_box: BoxShape3D = BoxShape3D.new()
	floor_box.size = Vector3(120.0, 1.0, 120.0)
	floor_col.shape = floor_box
	floor_col.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(floor_col)
	test_root.add_child(floor_body)

	# Spawn P1 & P2
	var p1: CharacterBody3D = PlayerCharacterScript.new() as CharacterBody3D
	p1.set("player_id", 0)
	p1.set("auto_read_input", false)
	p1.position = Vector3(0.0, 0.1, 0.0)
	test_root.add_child(p1)

	var p2: CharacterBody3D = PlayerCharacterScript.new() as CharacterBody3D
	p2.set("player_id", 1)
	p2.set("auto_read_input", false)
	p2.position = Vector3(1.2, 0.1, 0.0)
	test_root.add_child(p2)

	var p1_profile: RefCounted = p1.get("profile") as RefCounted

	# 1. Camera-relative isometric movement direction at 45° yaw
	var right_dir: Vector3 = p1.call("camera_relative_dir", Vector2(1.0, 0.0)) as Vector3
	var expected_right: Vector3 = Vector3(1.0, 0.0, -1.0).normalized()
	_assert(right_dir.distance_to(expected_right) < 0.001, "Isometric right dir mismatch: " + str(right_dir))

	var fwd_dir: Vector3 = p1.call("camera_relative_dir", Vector2(0.0, -1.0)) as Vector3
	var expected_fwd: Vector3 = Vector3(-1.0, 0.0, -1.0).normalized()
	_assert(fwd_dir.distance_to(expected_fwd) < 0.001, "Isometric forward dir mismatch: " + str(fwd_dir))

	# Test actual movement along isometric forward
	var start_pos: Vector3 = p1.global_position
	var walk_frame: PlayerInputFrame = PlayerInputFrame.new()
	walk_frame.move_axis = Vector2(0.0, -1.0)
	for _i: int in range(15):
		p1.call("apply_input_frame", walk_frame, 1.0 / 60.0)
	var walk_delta: Vector3 = p1.global_position - start_pos
	_assert(walk_delta.x < -0.1 and walk_delta.z < -0.1, "Player should move along (-X, -Z) for W/Up at 45° yaw")
	var walk_dist: float = Vector2(walk_delta.x, walk_delta.z).length()

	# 2. Hold Sprint increases speed vs normal walk AND consumes 0 Stamina
	p1.position = Vector3(0.0, 0.1, 0.0)
	p1.velocity = Vector3.ZERO
	p1_profile.set("stamina", p1_profile.call("get_effective_max_stamina"))
	var stam_before_sprint: float = float(p1_profile.get("stamina"))
	var sprint_frame: PlayerInputFrame = PlayerInputFrame.new()
	sprint_frame.move_axis = Vector2(0.0, -1.0)
	sprint_frame.sprint_active = true
	for _i: int in range(15):
		p1.call("apply_input_frame", sprint_frame, 1.0 / 60.0)
	var sprint_dist: float = Vector2(p1.global_position.x, p1.global_position.z).length()
	_assert(sprint_dist > walk_dist * 1.25, "Sprint distance (%f) should exceed walk (%f)" % [sprint_dist, walk_dist])
	_assert(is_equal_approx(float(p1_profile.get("stamina")), stam_before_sprint), "Sprint MUST consume 0 Stamina")

	# 3. Tap Dodge consumes Stamina (18.0) & activates i-frames
	var stam_before_dodge: float = float(p1_profile.get("stamina"))
	var dodge_frame: PlayerInputFrame = PlayerInputFrame.new()
	dodge_frame.move_axis = Vector2(1.0, 0.0)
	dodge_frame.dodge_just_pressed = true
	p1.call("apply_input_frame", dodge_frame, 1.0 / 60.0)
	_assert(bool(p1.call("is_invulnerable")), "Tap Dodge must activate i-frames (is_invulnerable() == true)")
	_assert(float(p1_profile.get("stamina")) < stam_before_dodge - 17.0, "Tap Dodge must consume 18.0 Stamina")

	# Wait for dodge i-frames to expire
	var idle_frame: PlayerInputFrame = PlayerInputFrame.new()
	for _i: int in range(25):
		p1.call("apply_input_frame", idle_frame, 1.0 / 60.0)
	_assert(not bool(p1.call("is_invulnerable")), "Dodge i-frames should expire after 0.26s")

	# 4. Block & Parry window timing
	var parry_frame: PlayerInputFrame = PlayerInputFrame.new()
	parry_frame.block_just_pressed = true
	parry_frame.block_held = true
	p1.call("apply_input_frame", parry_frame, 0.02)
	_assert(bool(p1.call("is_parry_window")), "First 0.20s of Block must have is_parry_window() == true")
	_assert(bool(p1.call("is_blocking")), "Block must have is_blocking() == true")

	var hold_block_frame: PlayerInputFrame = PlayerInputFrame.new()
	hold_block_frame.block_held = true
	for _i: int in range(15):
		p1.call("apply_input_frame", hold_block_frame, 0.02)
	_assert(not bool(p1.call("is_parry_window")), "Parry window should expire after 0.20s")
	_assert(bool(p1.call("is_blocking")), "Holding block should keep is_blocking() == true after parry window")

	# Release block
	p1.call("apply_input_frame", idle_frame, 0.02)
	_assert(not bool(p1.call("is_blocking")) and not bool(p1.call("is_parry_window")), "Releasing block clears blocking & parry")

	# 5. Healing potion restores HP and decrements potion_charges from 3 -> 2
	var max_hp: float = float(p1_profile.call("get_effective_max_hp"))
	p1_profile.set("hp", max_hp * 0.40)
	_assert(int(p1_profile.get("potion_charges")) == 3, "Player starts with 3 potion charges")
	var potion_frame: PlayerInputFrame = PlayerInputFrame.new()
	potion_frame.potion_just_pressed = true
	p1.call("apply_input_frame", potion_frame, 0.016)
	_assert(int(p1_profile.get("potion_charges")) == 2, "Drinking potion must decrement potion_charges 3 -> 2")
	_assert(float(p1_profile.get("hp")) > max_hp * 0.80, "Drinking potion must restore 45% max HP")

	# 6. Downed state blocks movement, teammate holding Interact revives at 50% HP, both downed triggers all_players_downed
	var dmg_pkt: CombatTypes.DamagePacket = CombatTypes.DamagePacket.new()
	dmg_pkt.attacker_team = Terms.Team.ENEMIES
	var lethal_res: CombatTypes.DamageResult = CombatTypes.DamageResult.new()
	lethal_res.final_amount = 999.0
	p1.call("apply_damage_result", lethal_res, dmg_pkt)
	_assert(bool(p1.call("is_downed")), "Lethal damage must enter Downed state")
	_assert(not bool(coop_session.call("all_players_downed")), "Party is NOT wiped while P2 still stands")

	var downed_pos: Vector3 = p1.global_position
	p1.velocity = Vector3.ZERO
	p1.call("apply_input_frame", sprint_frame, 0.05)
	var downed_move_dist: float = Vector2(p1.global_position.x - downed_pos.x, p1.global_position.z - downed_pos.z).length()
	_assert(downed_move_dist < 0.01, "Downed state must block movement")

	# Move P2 next to P1 and hold Interact for 1.8s+
	p2.position = p1.position + Vector3(1.0, 0.0, 0.0)
	var revive_frame: PlayerInputFrame = PlayerInputFrame.new()
	revive_frame.interact_held = true
	for _i: int in range(120):
		p2.call("apply_input_frame", revive_frame, 1.0 / 60.0)
	_assert(not bool(p1.call("is_downed")), "Teammate holding Interact for 1.8s must revive downed player")
	_assert(is_equal_approx(float(p1_profile.get("hp")), max_hp * 0.50), "Revived player must have 50% max HP")

	# Both players downed -> all_players_downed() & party_wiped signal
	var lethal_p1: CombatTypes.DamageResult = CombatTypes.DamageResult.new()
	lethal_p1.final_amount = 999.0
	p1.call("apply_damage_result", lethal_p1, dmg_pkt)
	var lethal_p2: CombatTypes.DamageResult = CombatTypes.DamageResult.new()
	lethal_p2.final_amount = 999.0
	p2.call("apply_damage_result", lethal_p2, dmg_pkt)
	_assert(bool(coop_session.call("all_players_downed")), "all_players_downed() must be true when both players are down")
	_assert(_party_wiped_count >= 1, "EventBus.party_wiped must emit when all players are downed")

	# 7. Smoke check all 8 Species, 4 Enemy archetypes, NPC, and Interactables
	coop_session.call("revive_all_players")
	for sp: int in Terms.SpeciesId.values():
		var av: Node3D = AnimalVisualScript.new() as Node3D
		test_root.add_child(av)
		av.call("setup_species", sp as Terms.SpeciesId, Color.DIM_GRAY, Color.ORANGE, true)
		av.call("set_weapon", "ember_blade")
		av.call("update_animation", 0.016, {"speed_ratio": 0.8, "is_sprinting": false, "is_blocking": false, "is_downed": false})
		av.queue_free()

	for etype: String in ["bramble_slime", "bandit_ferret", "thorn_boar", "briar_warden"]:
		var en: CharacterBody3D = EnemyBaseScript.new() as CharacterBody3D
		en.set("enemy_type", etype)
		en.set("enemy_id", "test_" + etype)
		test_root.add_child(en)
		_assert(int(en.get("team")) == int(Terms.Team.ENEMIES), "Enemy must belong to ENEMIES team")

	var merchant: StaticBody3D = NPCCharacterScript.new() as StaticBody3D
	merchant.set("npc_role", "merchant")
	merchant.set("species", Terms.SpeciesId.BADGER)
	test_root.add_child(merchant)
	p1_profile.set("potion_charges", 1)
	p1_profile.set("gold", 20)
	merchant.call("interact", p1)
	_assert(int(p1_profile.get("potion_charges")) == 3, "Merchant must refill potions for Gold")
	_assert(int(p1_profile.get("gold")) == 12, "Main Zone merchant should charge 4 Gold per potion charge")

	var dummy: Node3D = InteractableScript.new() as Node3D
	dummy.set("interactable_type", "training_dummy")
	test_root.add_child(dummy)
	_assert(int(dummy.get("team")) == int(Terms.Team.NEUTRAL), "Training dummy must be NEUTRAL team")

	var chest: Node3D = InteractableScript.new() as Node3D
	chest.set("interactable_type", "treasure_chest")
	chest.set("loot_data", {"id": "test_gem", "name": "Test Gem", "type": "gear", "gold": 15})
	test_root.add_child(chest)
	var gold_before_chest: int = int(p1_profile.get("gold"))
	chest.call("interact", p1)
	_assert(int(p1_profile.get("gold")) == gold_before_chest + 15, "Chest interact awards personal Gold")

	if _failures.is_empty():
		print("TEST_MOVEMENT_PASS")
		quit(0)
	else:
		print("TEST_MOVEMENT_FAIL: " + str(_failures))
		quit(1)
