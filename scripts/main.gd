extends Node3D
## Root playable game orchestrator wiring Main Zone, Sunlit Meadow, DayNightCycle,
## ZoneManager, co-op PlayerCharacters, EnemyBase encounters, NPCs, Interactables,
## Combat/AbilityRunner/Projectiles, CouchCameraRig, GameHUD, and AudioManager.

var world_root: Node3D
var day_night_cycle: DayNightCycle
var zone_manager: ZoneManager
var camera_rig: CouchCameraRig
var hud: GameHUD
var audio_manager: AudioManager

var players_container: Node3D
var enemies_container: Node3D
var npcs_container: Node3D
var interactables_container: Node3D
var drops_container: Node3D

var player_nodes: Array[PlayerCharacter] = []
var enemy_nodes: Array[EnemyBase] = []
var npc_nodes: Array[NPCCharacter] = []
var interactable_nodes: Array[Interactable] = []
var ability_runners: Dictionary = {}
var actor_map: Dictionary = {}
var _player_hitboxes: Dictionary = {}
var _enemy_hitboxes: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_world_and_systems()
	_connect_global_events()


func _exit_tree() -> void:
	_disconnect_global_events()


func _build_world_and_systems() -> void:
	world_root = Node3D.new()
	world_root.name = "WorldRoot"
	world_root.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world_root)

	day_night_cycle = DayNightCycle.new()
	day_night_cycle.name = "DayNightCycle"
	world_root.add_child(day_night_cycle)

	var main_data: Dictionary = MainZoneBuilder.build(world_root)
	var wild_data: Dictionary = WildZoneBuilder.build(world_root)

	_register_world_lights(main_data)
	_register_world_lights(wild_data)

	zone_manager = ZoneManager.new()
	zone_manager.name = "ZoneManager"
	world_root.add_child(zone_manager)
	zone_manager.bind_day_night_cycle(day_night_cycle)

	var main_regions: Array[Dictionary] = main_data.get("subzone_regions", []) as Array[Dictionary]
	var wild_regions: Array[Dictionary] = wild_data.get("subzone_regions", []) as Array[Dictionary]
	zone_manager.register_subzone_regions(main_regions)
	zone_manager.register_subzone_regions(wild_regions)

	players_container = Node3D.new()
	players_container.name = "Players"
	world_root.add_child(players_container)

	enemies_container = Node3D.new()
	enemies_container.name = "Enemies"
	world_root.add_child(enemies_container)

	npcs_container = Node3D.new()
	npcs_container.name = "NPCs"
	world_root.add_child(npcs_container)

	interactables_container = Node3D.new()
	interactables_container.name = "Interactables"
	world_root.add_child(interactables_container)

	drops_container = Node3D.new()
	drops_container.name = "Drops"
	world_root.add_child(drops_container)

	_spawn_npcs(main_data.get("npc_spawns", []) as Array[Dictionary])
	_spawn_npcs(wild_data.get("npc_spawns", []) as Array[Dictionary])

	_spawn_interactables(main_data.get("interactable_spawns", []) as Array[Dictionary])
	_spawn_interactables(wild_data.get("interactable_spawns", []) as Array[Dictionary])

	_spawn_enemies(main_data.get("enemy_spawns", []) as Array[Dictionary])
	_spawn_enemies(wild_data.get("enemy_spawns", []) as Array[Dictionary])

	var spawns: Array[Vector3] = main_data.get("player_spawns", []) as Array[Vector3]
	_spawn_players(spawns)

	camera_rig = CouchCameraRig.new()
	camera_rig.name = "CouchCameraRig"
	camera_rig.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(camera_rig)

	var vp: Viewport = get_viewport()
	if vp != null and vp.world_3d != null:
		camera_rig.set_world_3d(vp.world_3d)

	var tracked: Array[Node3D] = []
	for p: PlayerCharacter in player_nodes:
		if p.profile != null and p.profile.is_local:
			tracked.append(p)
	camera_rig.set_tracked_targets(tracked)
	camera_rig.snap_to_targets()

	hud = GameHUD.new()
	hud.name = "GameHUD"
	add_child(hud)
	hud.set_camera_rig(camera_rig)
	hud.refresh_hud()

	audio_manager = AudioManager.new()
	audio_manager.name = "AudioManager"
	add_child(audio_manager)


func _register_world_lights(zone_data: Dictionary) -> void:
	if day_night_cycle == null:
		return
	var lanterns: Array = zone_data.get("lantern_lights", []) as Array
	for light_val: Variant in lanterns:
		if light_val is OmniLight3D:
			day_night_cycle.register_lantern(light_val as OmniLight3D)

	var campfires: Array = zone_data.get("campfire_lights", []) as Array
	for fire_val: Variant in campfires:
		if fire_val is OmniLight3D:
			day_night_cycle.register_campfire_light(fire_val as OmniLight3D)

	var emissives: Array = zone_data.get("emissive_materials", []) as Array
	for mat_val: Variant in emissives:
		if mat_val is StandardMaterial3D:
			day_night_cycle.register_emissive_material(mat_val as StandardMaterial3D)


func _spawn_npcs(spawn_list: Array[Dictionary]) -> void:
	for spec: Dictionary in spawn_list:
		var npc: NPCCharacter = NPCCharacter.new()
		var npc_id: String = str(spec.get("id", "npc"))
		var npc_name: String = str(spec.get("name", "Townsfolk"))
		var raw_role: String = str(spec.get("role", "townsfolk"))
		var lower_role: String = raw_role.to_lower()
		var mapped_role: String = "townsfolk"
		if "merchant" in lower_role or "grocer" in lower_role:
			mapped_role = "merchant"
		elif "guild" in lower_role or "master" in lower_role or "warden" in lower_role or "chronicler" in lower_role:
			mapped_role = "guild_steward"

		var species: Terms.SpeciesId = int(spec.get("species", int(Terms.SpeciesId.BEAR))) as Terms.SpeciesId
		var dialogue_str: String = str(spec.get("dialogue", ""))
		var lines: Array[String] = []
		if not dialogue_str.is_empty():
			lines.append(dialogue_str)

		npc.name = "NPC_" + npc_id
		npc.position = spec.get("position", Vector3.ZERO) as Vector3
		npc.rotation.y = float(spec.get("facing_yaw", 0.0))
		npcs_container.add_child(npc)
		npc.configure(npc_id, npc_name, mapped_role, species, lines)
		npc_nodes.append(npc)


func _spawn_interactables(spawn_list: Array[Dictionary]) -> void:
	for spec: Dictionary in spawn_list:
		var item_node: Interactable = Interactable.new()
		var item_id: String = str(spec.get("id", "interactable"))
		var item_type: String = str(spec.get("type", "treasure_chest"))
		var meta: Dictionary = spec.get("metadata", {}) as Dictionary
		var ft_id: String = str(meta.get("fast_travel_id", item_id))
		var loot: Dictionary = {}
		if item_type == "treasure_chest":
			loot = {
				"id": "ancient_sunlit_charm",
				"name": "Ancient Sunlit Charm",
				"type": "gear",
				"rarity": int(Terms.GearRarity.RARE),
				"gold": 35,
				"xp": 30,
			}

		item_node.name = "Interactable_" + item_id
		item_node.position = spec.get("position", Vector3.ZERO) as Vector3
		interactables_container.add_child(item_node)
		item_node.configure(item_type, item_id, loot, ft_id)

		if item_type == "training_dummy":
			var hurtbox: Hurtbox = Hurtbox.new()
			hurtbox.name = "Hurtbox"
			item_node.add_child(hurtbox)
			hurtbox.set_owner_actor(item_node)
			hurtbox.configure_shape(0.55, 1.5, Vector3(0.0, 0.85, 0.0))

			var status_comp: StatusComponent = StatusComponent.new()
			status_comp.name = "StatusComponent"
			item_node.add_child(status_comp)
			status_comp.set_owner_actor(item_node)
			actor_map[item_node.actor_id] = item_node
		elif item_type == "fast_travel_wagon":
			if not item_node.fast_travel_requested.is_connected(_on_fast_travel_requested):
				item_node.fast_travel_requested.connect(_on_fast_travel_requested)

		interactable_nodes.append(item_node)


func _spawn_enemies(spawn_list: Array[Dictionary]) -> void:
	for spec: Dictionary in spawn_list:
		var e_id: String = str(spec.get("id", ""))
		if not e_id.is_empty() and WorldState.defeated_enemy_ids.has(e_id):
			continue

		var enemy: EnemyBase = EnemyBase.new()
		var e_type: String = str(spec.get("enemy_type", "bramble_slime"))
		var is_obj: bool = bool(spec.get("is_objective_target", false))

		enemy.name = "Enemy_" + (e_id if not e_id.is_empty() else e_type)
		enemy.enemy_type = e_type
		enemy.enemy_id = e_id
		enemy.is_objective_target = is_obj
		enemy.position = spec.get("position", Vector3.ZERO) as Vector3
		enemies_container.add_child(enemy)
		enemy.configure(e_type, e_id, is_obj)

		if not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
			continue

		var hurtbox: Hurtbox = Hurtbox.new()
		hurtbox.name = "Hurtbox"
		enemy.add_child(hurtbox)
		hurtbox.set_owner_actor(enemy)
		var h_radius: float = 0.85 if e_type == "briar_warden" else 0.58
		var h_height: float = 1.9 if e_type == "briar_warden" else 1.35
		hurtbox.configure_shape(h_radius, h_height, Vector3(0.0, h_height * 0.5, 0.0))

		var status_comp: StatusComponent = StatusComponent.new()
		status_comp.name = "StatusComponent"
		enemy.add_child(status_comp)
		status_comp.set_owner_actor(enemy)

		var hitbox: Hitbox = Hitbox.new()
		hitbox.name = "EnemyHitbox"
		enemy.add_child(hitbox)
		hitbox.set_owner_actor(enemy)

		if not enemy.enemy_attack_triggered.is_connected(_on_enemy_attack_triggered):
			enemy.enemy_attack_triggered.connect(_on_enemy_attack_triggered)
		if not enemy.enemy_defeated.is_connected(_on_enemy_defeated):
			enemy.enemy_defeated.connect(_on_enemy_defeated)

		_enemy_hitboxes[enemy.actor_id] = hitbox
		actor_map[enemy.actor_id] = enemy
		enemy_nodes.append(enemy)


func _spawn_players(spawns: Array[Vector3]) -> void:
	var profiles: Array[CoopSession.PlayerProfile] = CoopSession.get_all_players()
	for i: int in range(profiles.size()):
		var profile: CoopSession.PlayerProfile = profiles[i]
		var player: PlayerCharacter = PlayerCharacter.new()
		player.name = "Player_%d_%s" % [profile.player_id, profile.display_name]
		player.player_id = profile.player_id
		var spawn_pos: Vector3 = spawns[i] if i < spawns.size() else Vector3(-2.0 + float(i) * 2.0, 0.2, -2.0)
		player.position = spawn_pos
		players_container.add_child(player)
		player.setup(profile.player_id)

		var hurtbox: Hurtbox = Hurtbox.new()
		hurtbox.name = "Hurtbox"
		player.add_child(hurtbox)
		hurtbox.set_owner_actor(player)
		hurtbox.configure_shape(0.48, 1.35, Vector3(0.0, 0.72, 0.0))

		var status_comp: StatusComponent = StatusComponent.new()
		status_comp.name = "StatusComponent"
		player.add_child(status_comp)
		status_comp.set_owner_actor(player)

		var runner: AbilityRunner = AbilityRunner.new()
		runner.name = "AbilityRunner"
		player.add_child(runner)
		runner.setup(profile.player_id, player)
		ability_runners[profile.player_id] = runner

		var melee_hitbox: Hitbox = Hitbox.new()
		melee_hitbox.name = "MeleeHitbox"
		player.add_child(melee_hitbox)
		melee_hitbox.set_owner_actor(player)
		_player_hitboxes[profile.player_id] = melee_hitbox

		if not player.basic_attack_triggered.is_connected(_on_player_basic_attack):
			player.basic_attack_triggered.connect(_on_player_basic_attack)
		if not player.ability_triggered.is_connected(_on_player_ability_triggered):
			player.ability_triggered.connect(_on_player_ability_triggered)
		if not player.synergy_requested.is_connected(_on_player_synergy_requested):
			player.synergy_requested.connect(_on_player_synergy_requested)

		actor_map[player.actor_id] = player
		player_nodes.append(player)
		zone_manager.update_player_location(profile.player_id, player.global_position)


func _connect_global_events() -> void:
	if not EventBus.item_dropped.is_connected(_on_item_dropped):
		EventBus.item_dropped.connect(_on_item_dropped)
	if not EventBus.party_wiped.is_connected(_on_party_wiped):
		EventBus.party_wiped.connect(_on_party_wiped)
	if not EventBus.pause_toggled.is_connected(_on_pause_toggled):
		EventBus.pause_toggled.connect(_on_pause_toggled)


func _disconnect_global_events() -> void:
	if EventBus.item_dropped.is_connected(_on_item_dropped):
		EventBus.item_dropped.disconnect(_on_item_dropped)
	if EventBus.party_wiped.is_connected(_on_party_wiped):
		EventBus.party_wiped.disconnect(_on_party_wiped)
	if EventBus.pause_toggled.is_connected(_on_pause_toggled):
		EventBus.pause_toggled.disconnect(_on_pause_toggled)


func _physics_process(_delta: float) -> void:
	for p: PlayerCharacter in player_nodes:
		if is_instance_valid(p) and p.profile != null and p.profile.is_local:
			var frame: PlayerInputFrame = InputRouter.get_input_frame(p.player_id)
			if frame.pause_just_pressed:
				WorldState.set_paused(not WorldState.is_paused, p.player_id)
				break

	if WorldState.is_paused:
		return

	for p: PlayerCharacter in player_nodes:
		if is_instance_valid(p):
			zone_manager.update_player_location(p.player_id, p.global_position)


func _on_player_basic_attack(
	player_node: Node3D,
	weapon_def: CombatTypes.WeaponDef,
	combo_step: int,
	origin: Vector3,
	facing: Vector3
) -> void:
	var player: PlayerCharacter = player_node as PlayerCharacter
	if player == null:
		return
	var w_def: CombatTypes.WeaponDef = weapon_def if weapon_def != null else CombatTypes.get_weapon("oak_sword")
	var stats: Dictionary = player.get_combat_stats()
	var flat_facing: Vector3 = Vector3(facing.x, 0.0, facing.z).normalized()
	if flat_facing.length_squared() < 0.001:
		flat_facing = Vector3.FORWARD

	var packet: CombatTypes.DamagePacket = CombatTypes.DamagePacket.new()
	packet.attacker_id = player.player_id
	packet.attacker_team = Terms.Team.PLAYERS
	packet.combat_category = w_def.combat_category
	packet.damage_type = w_def.damage_type
	packet.base_amount = w_def.base_damage * (1.28 if combo_step == 3 else 1.0)
	packet.crit_chance = float(stats.get("crit_chance", 0.05))
	packet.crit_multiplier = 2.0 + float(stats.get("crit_damage", 0.0))
	packet.allow_friendly_fire = false

	if w_def.combat_category == Terms.CombatCategory.MELEE:
		var hitbox: Hitbox = _player_hitboxes.get(player.player_id, null) as Hitbox
		if hitbox != null:
			var reach: float = maxf(1.8, w_def.attack_range)
			hitbox.configure_sphere(reach * 0.62, flat_facing * (reach * 0.55) + Vector3(0.0, 0.75, 0.0))
			hitbox.activate(packet, 0.16, stats, player, 6.5 if combo_step == 3 else 4.2)
		CombatVFX.spawn_slash_arc(world_root, player.global_position, flat_facing, w_def.accent_color, w_def.attack_range * 0.85)
	else:
		var style: String = "arrow" if w_def.combat_category == Terms.CombatCategory.RANGED else "wind_bolt"
		var speed: float = 17.0 if style == "arrow" else 14.0
		var proj: CombatProjectile = CombatProjectile.new()
		world_root.add_child(proj)
		proj.setup(
			style,
			origin + flat_facing * 0.75 + Vector3(0.0, 0.15, 0.0),
			flat_facing,
			speed,
			packet,
			stats,
			player,
			w_def.attack_range + 2.5,
			0
		)


func _on_player_ability_triggered(
	player_node: Node3D,
	slot_idx: int,
	origin: Vector3,
	facing: Vector3
) -> void:
	var player: PlayerCharacter = player_node as PlayerCharacter
	if player == null:
		return
	var runner: AbilityRunner = ability_runners.get(player.player_id, null) as AbilityRunner
	if runner != null:
		runner.trigger_ability(slot_idx, origin, facing)


func _on_player_synergy_requested(
	player_node: Node3D,
	origin: Vector3,
	facing: Vector3
) -> void:
	var player: PlayerCharacter = player_node as PlayerCharacter
	if player == null:
		return
	var runner: AbilityRunner = ability_runners.get(player.player_id, null) as AbilityRunner
	if runner != null:
		runner.trigger_synergy(origin, facing)


func _on_enemy_attack_triggered(
	enemy_node: Node3D,
	attack_data: Dictionary,
	origin: Vector3,
	facing: Vector3
) -> void:
	var enemy: EnemyBase = enemy_node as EnemyBase
	if enemy == null or not is_instance_valid(enemy):
		return

	var stats: Dictionary = enemy.get_combat_stats()
	var flat_facing: Vector3 = Vector3(facing.x, 0.0, facing.z).normalized()
	if flat_facing.length_squared() < 0.001:
		flat_facing = Vector3.FORWARD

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
		world_root.add_child(proj)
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
		var vfx_color: Color = Color(0.75, 0.48, 0.96) if enemy.enemy_type == "briar_warden" else Color(0.95, 0.56, 0.28)
		CombatVFX.spawn_slash_arc(world_root, enemy.global_position, flat_facing, vfx_color, radius)


func _on_enemy_defeated(
	enemy_node: Node3D,
	enemy_id: String,
	_is_objective_target: bool,
	world_pos: Vector3
) -> void:
	var enemy: EnemyBase = enemy_node as EnemyBase
	if enemy != null:
		actor_map.erase(enemy.actor_id)
		_enemy_hitboxes.erase(enemy.actor_id)
		enemy_nodes.erase(enemy)
		if enemy.enemy_type == "briar_warden":
			var trophy: Dictionary = {
				"id": "briar_warden_crest",
				"name": "Briar Warden Crest",
				"type": "gear",
				"rarity": int(Terms.GearRarity.RARE),
				"gold": 20,
			}
			_spawn_dropped_item("drop_boss_" + enemy_id, trophy, world_pos + Vector3(0.0, 0.0, 0.8))


func _on_item_dropped(drop_id: String, item_data: Dictionary, world_position: Vector3, _dropper_id: int) -> void:
	_spawn_dropped_item(drop_id, item_data, world_position)


func _spawn_dropped_item(drop_id: String, item_data: Dictionary, world_position: Vector3) -> void:
	var drop_node: Interactable = Interactable.new()
	drop_node.name = "Drop_" + drop_id
	drop_node.position = Vector3(world_position.x, maxf(0.0, world_position.y), world_position.z)
	drops_container.add_child(drop_node)
	drop_node.configure("dropped_item", drop_id, item_data)
	interactable_nodes.append(drop_node)


func _on_fast_travel_requested(_player: PlayerCharacter, _destination_point_id: String, destination_pos: Vector3) -> void:
	for i: int in range(player_nodes.size()):
		var p: PlayerCharacter = player_nodes[i]
		if not is_instance_valid(p):
			continue
		p.velocity = Vector3.ZERO
		p.global_position = destination_pos + Vector3(-1.3 + float(i) * 2.6, 0.25, 0.0)
		zone_manager.update_player_location(p.player_id, p.global_position)
	if camera_rig != null:
		camera_rig.snap_to_targets()


func _on_party_wiped(respawn_position: Vector3) -> void:
	CoopSession.revive_all_players()
	for i: int in range(player_nodes.size()):
		var p: PlayerCharacter = player_nodes[i]
		if not is_instance_valid(p):
			continue
		p.revive_progress = 0.0
		p.velocity = Vector3.ZERO
		p.global_position = respawn_position + Vector3(-1.2 + float(i) * 2.4, 0.25, 0.0)
		zone_manager.update_player_location(p.player_id, p.global_position)
	if camera_rig != null:
		camera_rig.snap_to_targets()
	EventBus.notification_banner.emit(
		"Party Revived",
		"Regrouped at Fast Travel Point with no penalty.",
		Color(0.56, 0.88, 0.62)
	)


func _on_pause_toggled(paused: bool, _source_player_id: int) -> void:
	get_tree().paused = paused


func get_player_node(player_id: int) -> PlayerCharacter:
	for p: PlayerCharacter in player_nodes:
		if is_instance_valid(p) and p.player_id == player_id:
			return p
	return null
