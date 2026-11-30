extends Node3D
## Root playable game orchestrator wiring Main Zone, Sunlit Meadow, DayNightCycle,
## ZoneManager, co-op PlayerCharacters (1-4P), EnemyBase & EncounterManager,
## ElementalInteractions, QuestManager, GroupVoteSystem, Economy/Crafting/Housing/
## Stitching/Guild/ArenaTraining systems, CouchCameraRig, GameHUD, AudioManager,
## and all 7 UI CanvasLayer overlays.

var world_root: Node3D
var day_night_cycle: DayNightCycle
var zone_manager: ZoneManager
var interior_manager: InteriorManager
var camera_rig: CouchCameraRig
var hud: GameHUD
var audio_manager: AudioManager

# Core gameplay systems
var elemental_interactions: ElementalInteractions
var encounter_manager: EncounterManager
var quest_manager: QuestManager
var group_vote_system: GroupVoteSystem
var inventory_manager: InventoryManager
var merchant_system: MerchantSystem
var save_manager: SaveManager
var ability_roll_system: AbilityRollSystem
var passive_engine: PassiveAbilityEngine
var crafting_system: CraftingSystem
var stitching_shop: StitchingShop
var housing_system: HousingSystem
var guild_system: GuildSystem
var arena_training_system: ArenaTrainingSystem

# UI CanvasLayer overlays + Title Screen + Personal Menus + Couch Join + Debug Menu
var title_screen_ui: TitleScreenUI
var personal_menu_overlay: PersonalMenuOverlay
var couch_join_panel: CouchJoinPanel
var character_creation_ui: CharacterCreationUI
var ability_roll_ui: AbilityRollUI
var inventory_shop_ui: InventoryShopUI
var dialogue_ui: DialogueUI
var map_ui: MapUI
var life_systems_ui: LifeSystemsUI
var settings_ui: SettingsUI
var debug_menu_ui: DebugMenuUI

var _in_title_screen: bool = false
var _creating_from_title: bool = false
var _last_creation_skip_intro: bool = true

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
var _npc_specs: Dictionary = {}
var _wild_data: Dictionary = {}
var _main_data: Dictionary = {}
var _debug_enemies: Array[EnemyBase] = []
var _split_cam_test_active: bool = false
var _last_pause_toggle_msec: int = -9999


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_world_and_systems()
	_attach_ui_overlays()
	_connect_global_events()
	_load_saved_account_state()
	enter_title_screen()


func _exit_tree() -> void:
	_disconnect_global_events()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var kev: InputEventKey = event as InputEventKey
	if not kev.pressed or kev.echo:
		return
	if _is_any_modal_open() or WorldState.is_paused:
		return
	match kev.keycode:
		KEY_H:
			_on_hud_open_services()
		KEY_F1:
			_on_hud_open_settings()


func _build_world_and_systems() -> void:
	world_root = Node3D.new()
	world_root.name = "WorldRoot"
	world_root.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world_root)

	day_night_cycle = DayNightCycle.new()
	day_night_cycle.name = "DayNightCycle"
	world_root.add_child(day_night_cycle)

	_main_data = MainZoneBuilder.build(world_root)
	_wild_data = WildZoneBuilder.build(world_root)

	if _main_data.has("pvp_arena_bounds") and _main_data["pvp_arena_bounds"] is AABB:
		WorldState.set_pvp_arena_bounds(_main_data["pvp_arena_bounds"] as AABB)
	if _main_data.has("training_grounds_bounds") and _main_data["training_grounds_bounds"] is AABB:
		WorldState.set_training_grounds_bounds(_main_data["training_grounds_bounds"] as AABB)

	_register_world_lights(_main_data)
	_register_world_lights(_wild_data)

	zone_manager = ZoneManager.new()
	zone_manager.name = "ZoneManager"
	world_root.add_child(zone_manager)
	zone_manager.bind_day_night_cycle(day_night_cycle)

	var main_regions: Array[Dictionary] = _main_data.get("subzone_regions", []) as Array[Dictionary]
	var wild_regions: Array[Dictionary] = _wild_data.get("subzone_regions", []) as Array[Dictionary]
	zone_manager.register_subzone_regions(main_regions)
	zone_manager.register_subzone_regions(wild_regions)
	var wild_secrets: Array[Dictionary] = _wild_data.get("secret_markers", []) as Array[Dictionary]
	zone_manager.register_secret_markers(wild_secrets)
	if not zone_manager.zone_reentered.is_connected(_on_zone_reentered):
		zone_manager.zone_reentered.connect(_on_zone_reentered)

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

	# Core gameplay systems
	elemental_interactions = ElementalInteractions.new()
	elemental_interactions.name = "ElementalInteractions"
	world_root.add_child(elemental_interactions)

	encounter_manager = EncounterManager.new()
	encounter_manager.name = "EncounterManager"
	world_root.add_child(encounter_manager)
	encounter_manager.set_spawn_parent(enemies_container)

	quest_manager = QuestManager.new()
	group_vote_system = quest_manager.vote_system

	inventory_manager = InventoryManager.new()
	merchant_system = MerchantSystem.new()
	save_manager = SaveManager.new()
	ability_roll_system = AbilityRollSystem.new()
	passive_engine = PassiveAbilityEngine.new()
	crafting_system = CraftingSystem.new(inventory_manager)
	stitching_shop = StitchingShop.new(inventory_manager)
	housing_system = HousingSystem.new(inventory_manager)
	guild_system = GuildSystem.new(inventory_manager)
	arena_training_system = ArenaTrainingSystem.new()

	_spawn_npcs(_main_data.get("npc_spawns", []) as Array[Dictionary])
	_spawn_npcs(_wild_data.get("npc_spawns", []) as Array[Dictionary])

	_spawn_interactables(_main_data.get("interactable_spawns", []) as Array[Dictionary])
	_spawn_interactables(_wild_data.get("interactable_spawns", []) as Array[Dictionary])

	_spawn_enemies(_main_data.get("enemy_spawns", []) as Array[Dictionary], Terms.ZoneId.MAIN_ZONE)
	_spawn_enemies(_wild_data.get("enemy_spawns", []) as Array[Dictionary], Terms.ZoneId.SUNLIT_MEADOW)
	_spawn_wild_hazards(_wild_data.get("hazard_markers", []) as Array[Dictionary])

	var spawns: Array[Vector3] = _main_data.get("player_spawns", []) as Array[Vector3]
	_spawn_players(spawns)

	# Initialize Story Arc 1 Main Quest & ensure Starting Homes
	quest_manager.start_quest("msq_1_road_to_meadow")
	for p_prof: CoopSession.PlayerProfile in CoopSession.get_all_players():
		housing_system.ensure_starting_home(p_prof)

	camera_rig = CouchCameraRig.new()
	camera_rig.name = "CouchCameraRig"
	camera_rig.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(camera_rig)

	var vp: Viewport = get_viewport()
	if vp != null and vp.world_3d != null:
		camera_rig.set_world_3d(vp.world_3d)

	sync_camera_targets()

	hud = GameHUD.new()
	hud.name = "GameHUD"
	add_child(hud)
	hud.set_camera_rig(camera_rig)
	hud.refresh_hud()

	interior_manager = InteriorManager.new()
	interior_manager.name = "InteriorManager"
	world_root.add_child(interior_manager)
	var doors_raw: Array = _main_data.get("building_doors", []) as Array
	var typed_doors: Array[Dictionary] = []
	for d_val: Variant in doors_raw:
		if d_val is Dictionary:
			typed_doors.append(d_val as Dictionary)
	interior_manager.setup(
		world_root,
		typed_doors,
		func() -> Array: return player_nodes,
		camera_rig,
		interactables_container
	)
	_spawn_npcs(interior_manager.get_interior_npc_spawns())
	_spawn_interactables(interior_manager.get_interior_interactable_spawns())
	_register_world_lights(interior_manager.get_interior_lights())
	var p0_prof_home: CoopSession.PlayerProfile = CoopSession.get_player(0)
	if p0_prof_home != null:
		interior_manager.sync_starting_home(housing_system, p0_prof_home)
	if not interior_manager.door_prompt_changed.is_connected(_on_interior_door_prompt_changed):
		interior_manager.door_prompt_changed.connect(_on_interior_door_prompt_changed)

	audio_manager = AudioManager.new()
	audio_manager.name = "AudioManager"
	add_child(audio_manager)


func _attach_ui_overlays() -> void:
	title_screen_ui = TitleScreenUI.new()
	title_screen_ui.name = "TitleScreenUI"
	add_child(title_screen_ui)
	if not title_screen_ui.continue_requested.is_connected(_on_title_continue_requested):
		title_screen_ui.continue_requested.connect(_on_title_continue_requested)
	if not title_screen_ui.play_character_requested.is_connected(_on_title_play_character_requested):
		title_screen_ui.play_character_requested.connect(_on_title_play_character_requested)
	if not title_screen_ui.create_character_requested.is_connected(_on_title_create_character_requested):
		title_screen_ui.create_character_requested.connect(_on_title_create_character_requested)
	if not title_screen_ui.delete_character_requested.is_connected(_on_title_delete_character_requested):
		title_screen_ui.delete_character_requested.connect(_on_title_delete_character_requested)
	if not title_screen_ui.settings_requested.is_connected(_on_title_settings_requested):
		title_screen_ui.settings_requested.connect(_on_title_settings_requested)
	if not title_screen_ui.quit_requested.is_connected(_on_title_quit_requested):
		title_screen_ui.quit_requested.connect(_on_title_quit_requested)

	personal_menu_overlay = PersonalMenuOverlay.new()
	personal_menu_overlay.name = "PersonalMenuOverlay"
	add_child(personal_menu_overlay)
	personal_menu_overlay.setup(
		inventory_manager,
		ability_roll_system,
		passive_engine,
		_get_player_drop_position
	)
	if not personal_menu_overlay.item_action_performed.is_connected(_on_personal_menu_item_action):
		personal_menu_overlay.item_action_performed.connect(_on_personal_menu_item_action)
	if not personal_menu_overlay.stats_updated.is_connected(_on_character_stats_updated):
		personal_menu_overlay.stats_updated.connect(_on_character_stats_updated)
	if not personal_menu_overlay.ability_updated.is_connected(_on_personal_menu_ability_updated):
		personal_menu_overlay.ability_updated.connect(_on_personal_menu_ability_updated)
	if not personal_menu_overlay.leave_party_requested.is_connected(leave_guest_player):
		personal_menu_overlay.leave_party_requested.connect(leave_guest_player)

	couch_join_panel = CouchJoinPanel.new()
	couch_join_panel.name = "CouchJoinPanel"
	add_child(couch_join_panel)
	if not couch_join_panel.guest_joined.is_connected(_on_couch_guest_joined):
		couch_join_panel.guest_joined.connect(_on_couch_guest_joined)

	character_creation_ui = CharacterCreationUI.new()
	character_creation_ui.name = "CharacterCreationUI"
	add_child(character_creation_ui)

	ability_roll_ui = AbilityRollUI.new()
	ability_roll_ui.name = "AbilityRollUI"
	add_child(ability_roll_ui)
	ability_roll_ui.setup(ability_roll_system, passive_engine)

	inventory_shop_ui = InventoryShopUI.new()
	inventory_shop_ui.name = "InventoryShopUI"
	add_child(inventory_shop_ui)
	inventory_shop_ui.set_managers(inventory_manager, merchant_system)
	inventory_shop_ui.set_drop_position_getter(_get_player_drop_position)

	dialogue_ui = DialogueUI.new()
	dialogue_ui.name = "DialogueUI"
	add_child(dialogue_ui)

	map_ui = MapUI.new()
	map_ui.name = "MapUI"
	add_child(map_ui)
	map_ui.bind_systems(zone_manager, quest_manager, _wild_data)
	if not map_ui.fast_travel_selected.is_connected(_on_map_fast_travel_selected):
		map_ui.fast_travel_selected.connect(_on_map_fast_travel_selected)

	life_systems_ui = LifeSystemsUI.new()
	life_systems_ui.name = "LifeSystemsUI"
	add_child(life_systems_ui)
	life_systems_ui.set_systems(
		crafting_system,
		stitching_shop,
		housing_system,
		guild_system,
		arena_training_system
	)

	settings_ui = SettingsUI.new()
	settings_ui.name = "SettingsUI"
	add_child(settings_ui)

	debug_menu_ui = DebugMenuUI.new()
	debug_menu_ui.name = "DebugMenuUI"
	add_child(debug_menu_ui)
	debug_menu_ui.setup({
		"inventory_manager": inventory_manager,
		"crafting_system": crafting_system,
		"housing_system": housing_system,
		"ability_roll_system": ability_roll_system,
		"interior_manager": interior_manager,
	})
	if not debug_menu_ui.ui_closed.is_connected(_on_any_modal_closed):
		debug_menu_ui.ui_closed.connect(_on_any_modal_closed)
	if not debug_menu_ui.open_character_creation_requested.is_connected(_on_hud_open_new_character):
		debug_menu_ui.open_character_creation_requested.connect(_on_hud_open_new_character)
	if not debug_menu_ui.trigger_story_vote_requested.is_connected(_on_debug_trigger_story_vote):
		debug_menu_ui.trigger_story_vote_requested.connect(_on_debug_trigger_story_vote)
	if not debug_menu_ui.open_fast_travel_map_requested.is_connected(_on_debug_open_fast_travel_map):
		debug_menu_ui.open_fast_travel_map_requested.connect(_on_debug_open_fast_travel_map)
	if not debug_menu_ui.teleport_requested.is_connected(_on_debug_teleport_requested):
		debug_menu_ui.teleport_requested.connect(_on_debug_teleport_requested)
	if not debug_menu_ui.interior_teleport_requested.is_connected(_on_debug_interior_teleport_requested):
		debug_menu_ui.interior_teleport_requested.connect(_on_debug_interior_teleport_requested)
	if not debug_menu_ui.exit_interior_requested.is_connected(_on_debug_exit_interior_requested):
		debug_menu_ui.exit_interior_requested.connect(_on_debug_exit_interior_requested)
	if not debug_menu_ui.spawn_enemy_requested.is_connected(_on_debug_spawn_enemy):
		debug_menu_ui.spawn_enemy_requested.connect(_on_debug_spawn_enemy)
	if not debug_menu_ui.clear_enemies_requested.is_connected(_on_debug_clear_enemies):
		debug_menu_ui.clear_enemies_requested.connect(_on_debug_clear_enemies)
	if not debug_menu_ui.couch_player_count_requested.is_connected(_on_debug_couch_player_count):
		debug_menu_ui.couch_player_count_requested.connect(_on_debug_couch_player_count)
	if not debug_menu_ui.toggle_split_camera_test_requested.is_connected(_on_debug_toggle_split_camera_test):
		debug_menu_ui.toggle_split_camera_test_requested.connect(_on_debug_toggle_split_camera_test)

	if not character_creation_ui.ui_closed.is_connected(_on_character_creation_closed):
		character_creation_ui.ui_closed.connect(_on_character_creation_closed)
	if not character_creation_ui.creation_completed_with_options.is_connected(_on_character_creation_completed_with_options):
		character_creation_ui.creation_completed_with_options.connect(_on_character_creation_completed_with_options)
	if not character_creation_ui.creation_completed.is_connected(_on_character_creation_completed):
		character_creation_ui.creation_completed.connect(_on_character_creation_completed)
	if not character_creation_ui.species_changed.is_connected(_on_character_species_changed):
		character_creation_ui.species_changed.connect(_on_character_species_changed)
	if not character_creation_ui.stat_redistribution_applied.is_connected(_on_character_stats_updated):
		character_creation_ui.stat_redistribution_applied.connect(_on_character_stats_updated)
	if not ability_roll_ui.ui_closed.is_connected(_on_ability_ui_closed):
		ability_roll_ui.ui_closed.connect(_on_ability_ui_closed)
	if not ability_roll_ui.ability_chosen.is_connected(_on_ability_chosen):
		ability_roll_ui.ability_chosen.connect(_on_ability_chosen)
	if not ability_roll_ui.ability_equipped.is_connected(_on_ability_loadout_changed):
		ability_roll_ui.ability_equipped.connect(_on_ability_loadout_changed)
	if not inventory_shop_ui.ui_closed.is_connected(_on_any_modal_closed):
		inventory_shop_ui.ui_closed.connect(_on_any_modal_closed)
	if not inventory_shop_ui.item_action_performed.is_connected(_on_inventory_item_action):
		inventory_shop_ui.item_action_performed.connect(_on_inventory_item_action)
	if not dialogue_ui.dialogue_completed.is_connected(_on_any_modal_closed):
		dialogue_ui.dialogue_completed.connect(_on_any_modal_closed)
	if not dialogue_ui.story_vote_completed.is_connected(_on_story_vote_completed):
		dialogue_ui.story_vote_completed.connect(_on_story_vote_completed)
	if not map_ui.map_closed.is_connected(_on_map_ui_closed):
		map_ui.map_closed.connect(_on_map_ui_closed)
	if not life_systems_ui.ui_closed.is_connected(_on_any_modal_closed):
		life_systems_ui.ui_closed.connect(_on_any_modal_closed)
	if not life_systems_ui.action_performed.is_connected(_on_life_system_action):
		life_systems_ui.action_performed.connect(_on_life_system_action)
	if not settings_ui.ui_closed.is_connected(_on_any_modal_closed):
		settings_ui.ui_closed.connect(_on_any_modal_closed)

	if hud != null:
		hud.set_settings_ui(settings_ui)
		hud.set_interior_manager(interior_manager)
		hud.set_ability_runners(ability_runners)
		if not hud.open_character_requested.is_connected(_on_hud_open_character):
			hud.open_character_requested.connect(_on_hud_open_character)
		if not hud.open_new_character_requested.is_connected(_on_hud_open_new_character):
			hud.open_new_character_requested.connect(_on_hud_open_new_character)
		if not hud.open_abilities_requested.is_connected(_on_hud_open_abilities):
			hud.open_abilities_requested.connect(_on_hud_open_abilities)
		if not hud.open_inventory_requested.is_connected(_on_hud_open_inventory):
			hud.open_inventory_requested.connect(_on_hud_open_inventory)
		if not hud.open_map_requested.is_connected(_on_hud_open_map):
			hud.open_map_requested.connect(_on_hud_open_map)
		if not hud.open_services_requested.is_connected(_on_hud_open_services):
			hud.open_services_requested.connect(_on_hud_open_services)
		if not hud.open_settings_requested.is_connected(_on_hud_open_settings):
			hud.open_settings_requested.connect(_on_hud_open_settings)
		if not hud.save_game_requested.is_connected(_on_hud_save_game):
			hud.save_game_requested.connect(_on_hud_save_game)
		if not hud.open_party_requested.is_connected(_on_hud_open_party):
			hud.open_party_requested.connect(_on_hud_open_party)
		if not hud.return_to_title_requested.is_connected(_on_hud_return_to_title):
			hud.return_to_title_requested.connect(_on_hud_return_to_title)


func sync_camera_targets() -> void:
	if camera_rig == null:
		return
	var tracked: Array[Node3D] = []
	for p: PlayerCharacter in player_nodes:
		if is_instance_valid(p) and p.profile != null and p.profile.is_local:
			tracked.append(p)
	camera_rig.set_tracked_targets(tracked)
	camera_rig.snap_to_targets()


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
		var lines: Array[String] = []
		var raw_lines: Variant = spec.get("dialogue_lines", [])
		if raw_lines is Array:
			for l_val: Variant in raw_lines as Array:
				var line_str: String = str(l_val)
				if not line_str.is_empty():
					lines.append(line_str)
		var dialogue_str: String = str(spec.get("dialogue", ""))
		if lines.is_empty() and not dialogue_str.is_empty():
			lines.append(dialogue_str)

		npc.name = "NPC_" + npc_id
		npc.position = spec.get("position", Vector3.ZERO) as Vector3
		npc.rotation.y = float(spec.get("facing_yaw", 0.0))
		npcs_container.add_child(npc)
		npc.configure(npc_id, npc_name, mapped_role, species, lines)
		if not npc.npc_interacted.is_connected(_on_npc_interacted):
			npc.npc_interacted.connect(_on_npc_interacted)
		_npc_specs[npc_id] = spec.duplicate(true)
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
		item_node.set_meta("spec", spec.duplicate(true))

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

		if not item_node.interacted.is_connected(_on_interactable_interacted):
			item_node.interacted.connect(_on_interactable_interacted)

		interactable_nodes.append(item_node)


func _spawn_wild_hazards(hazard_markers: Array[Dictionary]) -> void:
	if encounter_manager == null:
		return
	for h_spec: Dictionary in hazard_markers:
		var h_id: String = str(h_spec.get("id", "hazard"))
		var h_type: String = str(h_spec.get("hazard_type", "bramble_patch"))
		var h_pos: Vector3 = h_spec.get("position", Vector3.ZERO) as Vector3
		var h_rad: float = float(h_spec.get("radius", 2.6))
		encounter_manager.spawn_environmental_hazard(h_id, h_type, h_pos, h_rad, Terms.ZoneId.SUNLIT_MEADOW)


func _spawn_enemies(spawn_list: Array[Dictionary], zone_id: Terms.ZoneId = Terms.ZoneId.SUNLIT_MEADOW) -> void:
	for spec: Dictionary in spawn_list:
		var e_id: String = str(spec.get("id", ""))
		var is_story_boss: bool = bool(spec.get("is_story_boss", false))
		var is_practice: bool = bool(spec.get("is_practice_enemy", false))
		if is_story_boss and WorldState.is_story_boss_defeated(e_id):
			continue
		if not is_practice and not e_id.is_empty() and WorldState.defeated_enemy_ids.has(e_id):
			continue

		if not e_id.is_empty():
			WorldState.register_enemy_zone(e_id, zone_id)

		var enemy: EnemyBase = EnemyBase.new()
		var e_type: String = str(spec.get("enemy_type", "bramble_slime"))
		var is_obj: bool = bool(spec.get("is_objective_target", false))
		var is_elite: bool = bool(spec.get("is_elite", false))

		enemy.name = "Enemy_" + (e_id if not e_id.is_empty() else e_type)
		enemy.enemy_type = e_type
		enemy.enemy_id = e_id
		enemy.is_objective_target = is_obj
		enemy.is_story_boss = is_story_boss
		enemy.position = spec.get("position", Vector3.ZERO) as Vector3
		enemy.zone_id = zone_id
		if is_practice:
			enemy.set_meta("is_practice_enemy", true)
			enemy.leash_bounds = _main_data.get("training_grounds_bounds", AABB()) as AABB
		enemies_container.add_child(enemy)
		enemy.configure(e_type, e_id, is_obj, is_elite)

		if not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
			continue

		_wire_enemy_node(enemy)


func _wire_enemy_node(enemy: EnemyBase) -> void:
	if enemy == null or not is_instance_valid(enemy):
		return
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

	if not enemy.enemy_attack_triggered.is_connected(_on_enemy_attack_triggered):
		enemy.enemy_attack_triggered.connect(_on_enemy_attack_triggered)
	if not enemy.enemy_defeated.is_connected(_on_enemy_defeated):
		enemy.enemy_defeated.connect(_on_enemy_defeated)
	if not enemy.reinforcement_wave_requested.is_connected(_on_boss_reinforcement_requested):
		enemy.reinforcement_wave_requested.connect(_on_boss_reinforcement_requested)

	_enemy_hitboxes[enemy.actor_id] = hitbox
	actor_map[enemy.actor_id] = enemy
	if not (enemy in enemy_nodes):
		enemy_nodes.append(enemy)


func _spawn_players(spawns: Array[Vector3]) -> void:
	var profiles: Array[CoopSession.PlayerProfile] = CoopSession.get_all_players()
	for i: int in range(profiles.size()):
		var profile: CoopSession.PlayerProfile = profiles[i]
		var spawn_pos: Vector3 = spawns[i] if i < spawns.size() else Vector3(-2.0 + float(i) * 2.0, 0.2, -2.0)
		_spawn_single_player(profile, spawn_pos)
	if hud != null:
		hud.set_ability_runners(ability_runners)


func _spawn_single_player(profile: CoopSession.PlayerProfile, spawn_pos: Vector3) -> PlayerCharacter:
	if profile == null:
		return null
	var player: PlayerCharacter = PlayerCharacter.new()
	player.name = "Player_%d_%s" % [profile.player_id, profile.display_name]
	player.player_id = profile.player_id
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
	if not player.heavy_attack_triggered.is_connected(_on_player_heavy_attack):
		player.heavy_attack_triggered.connect(_on_player_heavy_attack)
	if not player.ability_triggered.is_connected(_on_player_ability_triggered):
		player.ability_triggered.connect(_on_player_ability_triggered)
	if not player.synergy_requested.is_connected(_on_player_synergy_requested):
		player.synergy_requested.connect(_on_player_synergy_requested)

	actor_map[player.actor_id] = player
	player_nodes.append(player)
	zone_manager.update_player_location(profile.player_id, player.global_position)
	if hud != null:
		hud.set_ability_runners(ability_runners)
	return player


func _connect_global_events() -> void:
	if not EventBus.item_dropped.is_connected(_on_item_dropped):
		EventBus.item_dropped.connect(_on_item_dropped)
	if not EventBus.party_wiped.is_connected(_on_party_wiped):
		EventBus.party_wiped.connect(_on_party_wiped)
	if not EventBus.pause_toggled.is_connected(_on_pause_toggled):
		EventBus.pause_toggled.connect(_on_pause_toggled)
	if not EventBus.damage_dealt.is_connected(_on_damage_dealt):
		EventBus.damage_dealt.connect(_on_damage_dealt)
	if not EventBus.objective_updated.is_connected(_on_objective_updated):
		EventBus.objective_updated.connect(_on_objective_updated)
	if not EventBus.home_updated.is_connected(_on_home_updated):
		EventBus.home_updated.connect(_on_home_updated)
	if not EventBus.character_leveled_up.is_connected(_on_autosave_leveled_up):
		EventBus.character_leveled_up.connect(_on_autosave_leveled_up)
	if not EventBus.quest_updated.is_connected(_on_autosave_quest_updated):
		EventBus.quest_updated.connect(_on_autosave_quest_updated)
	if not EventBus.player_zone_changed.is_connected(_on_autosave_zone_changed):
		EventBus.player_zone_changed.connect(_on_autosave_zone_changed)
	if not InputRouter.debug_menu_requested.is_connected(_on_debug_menu_requested):
		InputRouter.debug_menu_requested.connect(_on_debug_menu_requested)
	if not InputRouter.map_requested.is_connected(_on_input_map_requested):
		InputRouter.map_requested.connect(_on_input_map_requested)
	if not InputRouter.open_inventory_requested.is_connected(_on_input_open_inventory):
		InputRouter.open_inventory_requested.connect(_on_input_open_inventory)
	if not InputRouter.open_character_requested.is_connected(_on_input_open_character):
		InputRouter.open_character_requested.connect(_on_input_open_character)
	if not InputRouter.open_abilities_requested.is_connected(_on_input_open_abilities):
		InputRouter.open_abilities_requested.connect(_on_input_open_abilities)
	if not InputRouter.zoom_step_requested.is_connected(_on_input_zoom_step):
		InputRouter.zoom_step_requested.connect(_on_input_zoom_step)
	if not InputRouter.unassigned_join_requested.is_connected(_on_unassigned_join_requested):
		InputRouter.unassigned_join_requested.connect(_on_unassigned_join_requested)


func _disconnect_global_events() -> void:
	if EventBus.item_dropped.is_connected(_on_item_dropped):
		EventBus.item_dropped.disconnect(_on_item_dropped)
	if EventBus.party_wiped.is_connected(_on_party_wiped):
		EventBus.party_wiped.disconnect(_on_party_wiped)
	if EventBus.pause_toggled.is_connected(_on_pause_toggled):
		EventBus.pause_toggled.disconnect(_on_pause_toggled)
	if EventBus.damage_dealt.is_connected(_on_damage_dealt):
		EventBus.damage_dealt.disconnect(_on_damage_dealt)
	if EventBus.objective_updated.is_connected(_on_objective_updated):
		EventBus.objective_updated.disconnect(_on_objective_updated)
	if EventBus.home_updated.is_connected(_on_home_updated):
		EventBus.home_updated.disconnect(_on_home_updated)
	if EventBus.character_leveled_up.is_connected(_on_autosave_leveled_up):
		EventBus.character_leveled_up.disconnect(_on_autosave_leveled_up)
	if EventBus.quest_updated.is_connected(_on_autosave_quest_updated):
		EventBus.quest_updated.disconnect(_on_autosave_quest_updated)
	if EventBus.player_zone_changed.is_connected(_on_autosave_zone_changed):
		EventBus.player_zone_changed.disconnect(_on_autosave_zone_changed)
	if InputRouter.debug_menu_requested.is_connected(_on_debug_menu_requested):
		InputRouter.debug_menu_requested.disconnect(_on_debug_menu_requested)
	if InputRouter.map_requested.is_connected(_on_input_map_requested):
		InputRouter.map_requested.disconnect(_on_input_map_requested)
	if InputRouter.open_inventory_requested.is_connected(_on_input_open_inventory):
		InputRouter.open_inventory_requested.disconnect(_on_input_open_inventory)
	if InputRouter.open_character_requested.is_connected(_on_input_open_character):
		InputRouter.open_character_requested.disconnect(_on_input_open_character)
	if InputRouter.open_abilities_requested.is_connected(_on_input_open_abilities):
		InputRouter.open_abilities_requested.disconnect(_on_input_open_abilities)
	if InputRouter.zoom_step_requested.is_connected(_on_input_zoom_step):
		InputRouter.zoom_step_requested.disconnect(_on_input_zoom_step)
	if InputRouter.unassigned_join_requested.is_connected(_on_unassigned_join_requested):
		InputRouter.unassigned_join_requested.disconnect(_on_unassigned_join_requested)


func _physics_process(_delta: float) -> void:
	var any_modal: bool = _is_any_modal_open()
	var pause_open: bool = hud != null and hud.is_pause_menu_visible()
	InputRouter.set_ui_blocking_gameplay(any_modal or pause_open)

	if not any_modal:
		for p: PlayerCharacter in player_nodes:
			if is_instance_valid(p) and p.profile != null and p.profile.is_local:
				var frame: PlayerInputFrame = InputRouter.get_input_frame(p.player_id)
				if frame.pause_just_pressed:
					_last_pause_toggle_msec = Time.get_ticks_msec()
					WorldState.set_paused(not WorldState.is_paused, p.player_id)
					break

	if WorldState.is_paused or any_modal:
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
	packet.allow_friendly_fire = player.profile.is_in_pvp_arena if player.profile != null else false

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


func _on_player_heavy_attack(
	player_node: Node3D,
	_weapon_def: CombatTypes.WeaponDef,
	_origin: Vector3,
	_facing: Vector3
) -> void:
	if player_node != null:
		EventBus.camera_shake_requested.emit(0.14, 0.12)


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


func _on_damage_dealt(
	target_id: int,
	packet: CombatTypes.DamagePacket,
	result: CombatTypes.DamageResult
) -> void:
	if result == null or packet == null:
		return
	var target_actor: Node3D = actor_map.get(target_id, null) as Node3D

	# Training Grounds risk-free protection: player HP never drops below 1.0 or enters Downed
	if target_actor is PlayerCharacter:
		var target_player: PlayerCharacter = target_actor as PlayerCharacter
		if target_player.profile != null and target_player.profile.is_in_training_grounds and arena_training_system != null:
			arena_training_system.apply_training_damage(target_player.profile, 0.0)

	# Training Grounds live DPS & crit telemetry
	if packet.attacker_team == Terms.Team.PLAYERS and result.final_amount > 0.0 and arena_training_system != null:
		var atk_prof: CoopSession.PlayerProfile = CoopSession.get_player(packet.attacker_id)
		var is_dummy_or_practice: bool = false
		if target_actor is Interactable and (target_actor as Interactable).interactable_type == "training_dummy":
			is_dummy_or_practice = true
		elif target_actor != null and target_actor.has_meta("is_practice_enemy"):
			is_dummy_or_practice = true
		if (atk_prof != null and atk_prof.is_in_training_grounds) or is_dummy_or_practice:
			arena_training_system.record_hit(packet.attacker_id, result.final_amount, result.was_crit)

	# Elemental Interactions (meaningful, optional reactions across Fire/Water/Ice/Earth/Wind/Lightning)
	if target_actor != null and not packet.is_healing and result.final_amount > 0.0 and elemental_interactions != null:
		if packet.source_ability_id != "elemental_reaction" and not packet.source_ability_id.begins_with("reaction_"):
			elemental_interactions.process_hit(
				target_actor,
				packet.damage_type,
				packet.attacker_id,
				result.hit_position,
				packet.attacker_team,
				packet.allow_friendly_fire
			)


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


func _on_boss_reinforcement_requested(enemy_node: Node3D, wave_specs: Array) -> void:
	if encounter_manager == null:
		return
	var origin: Vector3 = enemy_node.global_position if enemy_node != null else Vector3.ZERO
	var wave_id: String = "boss_wave_%d" % Time.get_ticks_msec()
	var typed_specs: Array[Dictionary] = []
	for s_val: Variant in wave_specs:
		if s_val is Dictionary:
			var s_dict: Dictionary = (s_val as Dictionary).duplicate(true)
			if not s_dict.has("position"):
				s_dict["position"] = origin + Vector3(randf_range(-3.0, 3.0), 0.0, randf_range(-3.0, 3.0))
			typed_specs.append(s_dict)
	var spawned: Array[EnemyBase] = encounter_manager.trigger_reinforcement_wave(wave_id, typed_specs, Terms.ZoneId.SUNLIT_MEADOW)
	for en: EnemyBase in spawned:
		_wire_enemy_node(en)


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
		if enemy.is_story_boss and not enemy_id.is_empty():
			WorldState.mark_story_boss_defeated(enemy_id)
		if enemy.has_meta("is_practice_enemy") and not enemy_id.is_empty():
			WorldState.defeated_enemy_ids.erase(enemy_id)
		if enemy.enemy_type == "briar_warden":
			var trophy: Dictionary = {
				"id": "briar_warden_crest",
				"name": "Briar Warden Crest",
				"type": "gear",
				"rarity": int(Terms.GearRarity.RARE),
				"gold": 20,
			}
			_spawn_dropped_item("drop_boss_" + enemy_id, trophy, world_pos + Vector3(0.0, 0.0, 0.8))


func _on_zone_reentered(zone_id: Terms.ZoneId) -> void:
	if zone_id != Terms.ZoneId.SUNLIT_MEADOW:
		return
	var wild_spawns: Array[Dictionary] = _wild_data.get("enemy_spawns", []) as Array[Dictionary]
	_spawn_enemies(wild_spawns, Terms.ZoneId.SUNLIT_MEADOW)


func _on_objective_updated(
	_objective_id: String,
	_title: String,
	progress: int,
	target: int,
	_completed: bool
) -> void:
	if quest_manager != null:
		quest_manager.sync_world_main_objective(progress, target)


func _on_npc_interacted(npc_node: Node3D, player: PlayerCharacter) -> void:
	var npc: NPCCharacter = npc_node as NPCCharacter
	if npc == null or player == null:
		return
	var pid: int = player.player_id
	var prof: CoopSession.PlayerProfile = player.profile if player.profile != null else CoopSession.get_player(pid)
	var cur_zone: Terms.ZoneId = prof.current_zone if prof != null else Terms.ZoneId.MAIN_ZONE
	var spec: Dictionary = _npc_specs.get(npc.npc_id, {}) as Dictionary
	var raw_role: String = str(spec.get("role", npc.npc_role))
	var lower_role: String = raw_role.to_lower()
	var has_full_dialogue: bool = bool(spec.get("has_full_dialogue", false))

	if "banker" in lower_role:
		if inventory_shop_ui != null:
			inventory_shop_ui.open_bank(prof, cur_zone)
	elif "species" in lower_role or "stylist" in lower_role:
		if character_creation_ui != null:
			character_creation_ui.open_species_shop(pid)
	elif "blacksmith" in lower_role:
		if life_systems_ui != null:
			life_systems_ui.open_ui(prof, 0, cur_zone)
	elif "stitch" in lower_role or "tailor" in lower_role:
		if life_systems_ui != null:
			life_systems_ui.open_ui(prof, 1, cur_zone)
	elif "property" in lower_role or "estate" in lower_role:
		if life_systems_ui != null:
			life_systems_ui.open_ui(prof, 2, cur_zone)
	elif "guild" in lower_role and "steward" in lower_role:
		if life_systems_ui != null:
			life_systems_ui.open_ui(prof, 3, cur_zone)
	elif "training" in lower_role and "master" in lower_role:
		if life_systems_ui != null:
			life_systems_ui.open_ui(prof, 4, cur_zone)
	elif "merchant" in lower_role or "vendor" in lower_role or "grocer" in lower_role:
		var merch_type: String = "caravan_merchant" if "caravan" in lower_role else "main_zone_merchant"
		if inventory_shop_ui != null:
			inventory_shop_ui.open_merchant(prof, merch_type, cur_zone)
	elif has_full_dialogue and dialogue_ui != null:
		dialogue_ui.open_dialogue(npc.display_name, npc.dialogue_lines, raw_role)


func _on_interactable_interacted(interactable: Node3D, player: PlayerCharacter) -> void:
	if interactable == null or player == null:
		return
	var pid: int = player.player_id
	var prof: CoopSession.PlayerProfile = player.profile if player.profile != null else CoopSession.get_player(pid)
	var cur_zone: Terms.ZoneId = prof.current_zone if prof != null else Terms.ZoneId.MAIN_ZONE
	var itype: String = str(interactable.get("interactable_type"))
	match itype:
		"bank_chest":
			if inventory_shop_ui != null:
				inventory_shop_ui.open_bank(prof, cur_zone)
		"species_mirror":
			if character_creation_ui != null:
				character_creation_ui.open_species_shop(pid)
		"crafting_anvil":
			if life_systems_ui != null:
				var spec: Dictionary = interactable.get_meta("spec", {}) as Dictionary
				var meta: Dictionary = spec.get("metadata", {}) as Dictionary
				var ws: String = str(meta.get("workshop", ""))
				life_systems_ui.open_ui(prof, 0, cur_zone, ws)
		"stitching_counter":
			if life_systems_ui != null:
				life_systems_ui.open_ui(prof, 1, cur_zone)
		"home_door":
			if life_systems_ui != null:
				life_systems_ui.open_ui(prof, 2, cur_zone)
		"personal_storage":
			if life_systems_ui != null:
				life_systems_ui.open_ui(prof, 2, cur_zone)
		"merchant_counter":
			if inventory_shop_ui != null:
				inventory_shop_ui.open_merchant(prof, "main_zone_merchant", cur_zone)
		"guild_board":
			if life_systems_ui != null:
				var g_spec: Dictionary = interactable.get_meta("spec", {}) as Dictionary
				var g_meta: Dictionary = g_spec.get("metadata", {}) as Dictionary
				var g_filter: String = str(g_meta.get("guild", g_meta.get("guild_id", "")))
				life_systems_ui.open_ui(prof, 3, cur_zone, g_filter)
		"quest_object":
			if quest_manager != null:
				quest_manager.start_quest("sq_lost_crate")
				quest_manager.advance_objective("sq_lost_crate", "recover_crates", 1)
		"quest_monument":
			if quest_manager != null:
				quest_manager.start_quest("sq_mossy_relic")
				quest_manager.advance_objective("sq_mossy_relic", "find_relic", 1)
		"story_monument":
			if quest_manager != null and dialogue_ui != null:
				var vote_state: Dictionary = quest_manager.start_story_choice_vote("msq_2_briar_overlook")
				if not vote_state.is_empty():
					dialogue_ui.open_story_vote(
						quest_manager.vote_system,
						"Overlook Shrine",
						str(vote_state.get("prompt", "Decide the fate of the Briar Shrine:"))
					)


func _on_item_dropped(drop_id: String, item_data: Dictionary, world_position: Vector3, dropper_id: int) -> void:
	var resolved_pos: Vector3 = world_position
	if resolved_pos == Vector3.ZERO:
		resolved_pos = _get_player_drop_position(dropper_id)
	_spawn_dropped_item(drop_id, item_data, resolved_pos)


func _spawn_dropped_item(drop_id: String, item_data: Dictionary, world_position: Vector3) -> void:
	var drop_node: Interactable = Interactable.new()
	drop_node.name = "Drop_" + drop_id
	drop_node.position = Vector3(world_position.x, maxf(0.0, world_position.y), world_position.z)
	drops_container.add_child(drop_node)
	drop_node.configure("dropped_item", drop_id, item_data)
	drop_node.interacted.connect(func(node_ref: Node3D, _picker: PlayerCharacter) -> void:
		WorldState.active_drops.erase(drop_id)
		interactable_nodes.erase(node_ref)
		if hud != null:
			hud.refresh_hud()
	)
	interactable_nodes.append(drop_node)


func _on_fast_travel_requested(player: PlayerCharacter, _destination_point_id: String, destination_pos: Vector3) -> void:
	if map_ui != null and player != null:
		map_ui.open_fast_travel(player.player_id)
		return
	_teleport_party_to(destination_pos)


func _on_map_fast_travel_selected(_player_id: int, _point_id: String, target_position: Vector3) -> void:
	if interior_manager != null and not interior_manager.get_current_building_id().is_empty():
		interior_manager.exit_current_building(true)
	_teleport_party_to(target_position)


func _teleport_party_to(destination_pos: Vector3) -> void:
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
	# Per design/settings.md: solo & couch-only pause locally; online/hybrid do NOT pause shared world
	var is_couch_only: bool = CoopSession.get_local_players().size() == CoopSession.get_player_count()
	get_tree().paused = paused and is_couch_only


func _on_hud_open_character() -> void:
	if character_creation_ui == null:
		return
	var p0: CoopSession.PlayerProfile = CoopSession.get_player(0)
	if p0 != null and p0.current_zone == Terms.ZoneId.MAIN_ZONE:
		character_creation_ui.open_stat_redistribution(0)
	else:
		character_creation_ui.open_creation(CoopSession.get_player_count(), true)


func _on_hud_open_new_character() -> void:
	if character_creation_ui == null:
		return
	character_creation_ui.open_creation(CoopSession.get_player_count(), true)


func _get_player_drop_position(player_id: int) -> Vector3:
	var p_node: PlayerCharacter = get_player_node(player_id)
	if p_node != null and is_instance_valid(p_node):
		var f: Vector3 = p_node.get_facing_dir()
		if f.length_squared() < 0.01:
			f = Vector3(0.0, 0.0, -1.0)
		return p_node.global_position + f * 0.9
	return Vector3(-2.0, 0.2, -1.0)


func _on_character_creation_completed_with_options(_created: Array, skip_intro: bool) -> void:
	_last_creation_skip_intro = skip_intro
	_creating_from_title = false


func _on_character_creation_closed() -> void:
	if _creating_from_title and _in_title_screen:
		_creating_from_title = false
		if title_screen_ui != null:
			title_screen_ui.open_title(save_manager)
			title_screen_ui.open_characters_view()
	_on_any_modal_closed()


func _on_character_creation_completed(_created: Array = []) -> void:
	var was_from_title: bool = _in_title_screen
	_creating_from_title = false
	if _in_title_screen:
		_in_title_screen = false
		if title_screen_ui != null:
			title_screen_ui.close_title()
		if hud != null:
			hud.visible = true

	var prev_positions: Dictionary = {}
	for p: PlayerCharacter in player_nodes:
		if is_instance_valid(p):
			prev_positions[p.player_id] = p.global_position
			actor_map.erase(p.actor_id)
			_player_hitboxes.erase(p.player_id)
			ability_runners.erase(p.player_id)
			p.queue_free()
	player_nodes.clear()

	var profiles: Array[CoopSession.PlayerProfile] = CoopSession.get_all_players()
	var spawns: Array[Vector3] = []
	for i: int in range(profiles.size()):
		var prof: CoopSession.PlayerProfile = profiles[i]
		housing_system.ensure_starting_home(prof)
		if not was_from_title and prev_positions.has(prof.player_id):
			spawns.append(prev_positions[prof.player_id] as Vector3)
		else:
			spawns.append(Vector3(-2.0 + float(i) * 2.2, 0.2, -2.0))
	_spawn_players(spawns)
	InputRouter.sync_player_devices_with_session()
	sync_camera_targets()
	if hud != null:
		hud.refresh_hud()
	_trigger_gameplay_autosave()
	if not _last_creation_skip_intro and not profiles.is_empty():
		_last_creation_skip_intro = true
		_start_short_introduction(profiles[0])


func _on_character_species_changed(player_id: int, _species_id: int) -> void:
	var p_node: PlayerCharacter = get_player_node(player_id)
	if p_node != null and is_instance_valid(p_node):
		p_node.setup(player_id)
	if hud != null:
		hud.refresh_hud()


func _on_character_stats_updated(_player_id: int) -> void:
	if hud != null:
		hud.refresh_hud()


func _on_inventory_item_action(action_name: String, _details: Dictionary = {}) -> void:
	if action_name in ["equip", "unequip", "buy_gear", "upgrade", "sell", "scrap"]:
		for p_node: PlayerCharacter in player_nodes:
			if is_instance_valid(p_node) and p_node.profile != null:
				p_node.set_weapon(p_node.profile.weapon_id)
	if hud != null:
		hud.refresh_hud()


func _on_ability_chosen(_player_id: int, _ability_id: String, _result: Dictionary = {}) -> void:
	if hud != null:
		hud.refresh_hud()


func _on_ability_loadout_changed(_player_id: int, _ability_id: String, _slot: int = 0) -> void:
	if hud != null:
		hud.refresh_hud()


func _on_life_system_action(_action_name: String, _result: Dictionary = {}) -> void:
	if hud != null:
		hud.refresh_hud()


func _on_story_vote_completed(_vote_id: String, win_opt: Dictionary) -> void:
	var opt_label: String = str(win_opt.get("label", "Decision Recorded"))
	var opt_id: String = str(win_opt.get("id", ""))
	if quest_manager != null:
		var st: Dictionary = quest_manager.get_quest_state("msq_2_briar_overlook")
		if not st.is_empty():
			st["story_choice"] = opt_id
			quest_manager.advance_objective("msq_2_briar_overlook", "shrine_choice", 1)
	EventBus.notification_banner.emit("Group Decision", "Party chose: %s" % opt_label, Color(0.96, 0.78, 0.34))
	if hud != null:
		hud.refresh_hud()


func _on_debug_trigger_story_vote() -> void:
	if quest_manager == null or dialogue_ui == null:
		return
	var vote_state: Dictionary = quest_manager.start_story_choice_vote("msq_2_briar_overlook")
	if not vote_state.is_empty():
		dialogue_ui.open_story_vote(
			quest_manager.vote_system,
			"Overlook Shrine",
			str(vote_state.get("prompt", "Decide the fate of the Briar Shrine:"))
		)


func _on_debug_open_fast_travel_map() -> void:
	if map_ui != null:
		map_ui.open_fast_travel(0)


func _on_hud_open_abilities() -> void:
	if ability_roll_ui == null:
		return
	if WorldState.get_pending_ability_roll_count(0) > 0:
		ability_roll_ui.open_roll_modal(0)
	else:
		ability_roll_ui.open_library_tab(0)


func _on_hud_open_inventory() -> void:
	if inventory_shop_ui != null:
		var p0: CoopSession.PlayerProfile = CoopSession.get_player(0)
		var cur_zone: Terms.ZoneId = p0.current_zone if p0 != null else Terms.ZoneId.MAIN_ZONE
		inventory_shop_ui.open_inventory(p0, InventoryShopUI.TabIndex.EQUIPMENT, cur_zone)


func _on_hud_open_map() -> void:
	if map_ui != null:
		var couch_only: bool = CoopSession.get_local_players().size() == CoopSession.get_player_count()
		map_ui.open_map(0, "zone", couch_only)


func _on_hud_open_services() -> void:
	if life_systems_ui != null:
		var p0: CoopSession.PlayerProfile = CoopSession.get_player(0)
		var cur_zone: Terms.ZoneId = p0.current_zone if p0 != null else Terms.ZoneId.MAIN_ZONE
		life_systems_ui.open_ui(p0, 0, cur_zone)


func _on_hud_open_settings() -> void:
	if settings_ui != null:
		settings_ui.open_settings()


func get_player_node(player_id: int) -> PlayerCharacter:
	for p: PlayerCharacter in player_nodes:
		if is_instance_valid(p) and p.player_id == player_id:
			return p
	return null


func _is_any_modal_open() -> bool:
	if title_screen_ui != null and title_screen_ui.is_open():
		return true
	if character_creation_ui != null and character_creation_ui.visible:
		return true
	if ability_roll_ui != null and ability_roll_ui.is_open():
		return true
	if inventory_shop_ui != null and inventory_shop_ui.is_open():
		return true
	if dialogue_ui != null and dialogue_ui.is_open():
		return true
	if map_ui != null and map_ui.is_open():
		return true
	if life_systems_ui != null and life_systems_ui.is_open():
		return true
	if settings_ui != null and settings_ui.is_open():
		return true
	if debug_menu_ui != null and debug_menu_ui.is_open():
		return true
	return false


func _on_ability_ui_closed(_player_id: int) -> void:
	_on_any_modal_closed()


func _on_map_ui_closed(_player_id: int) -> void:
	_on_any_modal_closed()


func _on_any_modal_closed() -> void:
	var any_modal: bool = _is_any_modal_open()
	var pause_open: bool = hud != null and hud.is_pause_menu_visible()
	InputRouter.set_ui_blocking_gameplay(any_modal or pause_open)
	if title_screen_ui != null and title_screen_ui.is_open() and not (settings_ui != null and settings_ui.is_open()):
		title_screen_ui.refresh_current_view()
	if not any_modal and pause_open and hud != null:
		hud.refocus_pause_menu()


# ------------------------------------------------------------------
# Title Screen, Reworked Save Flow, Short Introduction & Auto-Save
# ------------------------------------------------------------------

func _load_saved_account_state() -> void:
	if save_manager == null:
		return
	save_manager.load_account()
	if save_manager.has_any_save() and not CoopSession.has_created_first_character:
		CoopSession.has_created_first_character = true


func enter_title_screen() -> void:
	_in_title_screen = true
	_creating_from_title = false
	WorldState.set_paused(false, 0)
	if interior_manager != null and not interior_manager.get_current_building_id().is_empty():
		interior_manager.exit_current_building(true)
	var title_spawns: Array = _main_data.get("player_spawns", [Vector3(-2.0, 0.2, -2.0)]) as Array
	for idx: int in range(player_nodes.size()):
		var p_node: PlayerCharacter = player_nodes[idx]
		if is_instance_valid(p_node):
			var sp: Vector3 = title_spawns[idx] as Vector3 if idx < title_spawns.size() else Vector3(-2.0 + float(idx) * 2.0, 0.2, -2.0)
			p_node.velocity = Vector3.ZERO
			p_node.global_position = sp
	if camera_rig != null:
		camera_rig.snap_to_targets()
	if hud != null:
		hud.visible = false
	if personal_menu_overlay != null:
		personal_menu_overlay.close_all()
	if couch_join_panel != null:
		couch_join_panel.close_all()
	InputRouter.clear_all_personal_ui_states()
	if title_screen_ui != null:
		title_screen_ui.open_title(save_manager)
	InputRouter.set_global_ui_active(true)


func enter_gameplay_for_test() -> void:
	_in_title_screen = false
	_creating_from_title = false
	if title_screen_ui != null:
		title_screen_ui.close_title()
	if hud != null:
		hud.visible = true
		hud.refresh_hud()
	InputRouter.set_global_ui_active(false)
	InputRouter.sync_player_devices_with_session()


func _load_slot_and_enter_world(slot: int) -> void:
	if save_manager == null:
		return
	var loaded: RefCounted = save_manager.load_character(slot)
	if loaded == null or not (loaded is CoopSession.PlayerProfile):
		EventBus.notification_banner.emit("Load Failed", "Could not load character from slot %d." % (slot + 1), Color(0.95, 0.42, 0.34))
		return
	var profile: CoopSession.PlayerProfile = loaded as CoopSession.PlayerProfile
	CoopSession.set_single_player_session(profile)
	_in_title_screen = false
	_creating_from_title = false
	if title_screen_ui != null:
		title_screen_ui.close_title()
	if hud != null:
		hud.visible = true

	for p: PlayerCharacter in player_nodes:
		if is_instance_valid(p):
			actor_map.erase(p.actor_id)
			_player_hitboxes.erase(p.player_id)
			ability_runners.erase(p.player_id)
			p.queue_free()
	player_nodes.clear()

	housing_system.ensure_starting_home(profile)
	var spawn_pos: Vector3 = Vector3(-2.0, 0.2, -2.0)
	if profile.current_zone == Terms.ZoneId.SUNLIT_MEADOW:
		spawn_pos = Vector3(0.0, 0.2, 42.0)
	_spawn_players([spawn_pos])
	InputRouter.sync_player_devices_with_session()
	InputRouter.set_global_ui_active(false)
	sync_camera_targets()
	if interior_manager != null:
		interior_manager.sync_starting_home(housing_system, profile)
	if hud != null:
		hud.refresh_hud()
	save_manager.save_account()


func _on_title_continue_requested(slot: int) -> void:
	_load_slot_and_enter_world(slot)


func _on_title_play_character_requested(slot: int) -> void:
	_load_slot_and_enter_world(slot)


func _on_title_create_character_requested(slot: int) -> void:
	if character_creation_ui == null:
		return
	_creating_from_title = true
	if title_screen_ui != null:
		title_screen_ui.close_title()
	character_creation_ui.open_single_player_creation(slot, true)
	InputRouter.set_global_ui_active(true)


func _on_title_delete_character_requested(slot: int) -> void:
	if save_manager == null:
		return
	save_manager.delete_character(slot)
	if CoopSession.last_played_slot == slot:
		CoopSession.last_played_slot = save_manager.get_last_played_slot()
	save_manager.save_account()


func _on_title_settings_requested() -> void:
	if settings_ui != null:
		settings_ui.open_settings()


func _on_title_quit_requested() -> void:
	if save_manager != null and not _in_title_screen:
		save_manager.trigger_auto_save()
	get_tree().quit()


func _on_hud_open_party() -> void:
	EventBus.notification_banner.emit(
		"Open Party (Placeholder)",
		"Online hosting is coming soon. Friends can join locally in Main Zone with Options.",
		Color(0.56, 0.84, 0.96)
	)


func _on_hud_return_to_title() -> void:
	_trigger_gameplay_autosave()
	WorldState.set_paused(false, 0)
	if inventory_shop_ui != null and inventory_shop_ui.is_open():
		inventory_shop_ui.close_ui()
	if ability_roll_ui != null and ability_roll_ui.is_open():
		ability_roll_ui.close_ui()
	if character_creation_ui != null and character_creation_ui.visible:
		character_creation_ui.close_ui()
	if map_ui != null and map_ui.is_open():
		map_ui.close_map()
	if life_systems_ui != null and life_systems_ui.is_open():
		life_systems_ui.close_ui()
	if settings_ui != null and settings_ui.is_open():
		settings_ui.close_settings()
	if dialogue_ui != null and dialogue_ui.is_open():
		dialogue_ui.close_dialogue()
	enter_title_screen()


func _start_short_introduction(profile: CoopSession.PlayerProfile) -> void:
	if dialogue_ui == null or profile == null:
		return
	var pid: int = profile.player_id
	var move_g: String = ControllerUIHelper.get_prompt_for_player("move", pid)
	var dodge_g: String = ControllerUIHelper.get_prompt_for_player("dodge", pid)
	var atk_g: String = ControllerUIHelper.get_prompt_for_player("attack", pid)
	var heavy_g: String = ControllerUIHelper.get_prompt_for_player("heavy_attack", pid)
	var interact_g: String = ControllerUIHelper.get_prompt_for_player("interact", pid)
	var inv_g: String = ControllerUIHelper.get_prompt_for_player("open_inventory", pid)
	var map_g: String = ControllerUIHelper.get_prompt_for_player("map", pid)
	var lines: Array[String] = [
		"Welcome to Sunlit Plaza, %s! This Main Zone is your safe hub for shops, crafting, the Bank, and your Starting Home above the inn." % profile.display_name,
		"Move with %s. Tap %s to Dodge, or hold %s to Sprint without spending Stamina. Use %s for basic combos and %s for Heavy Attacks." % [move_g, dodge_g, dodge_g, atk_g, heavy_g],
		"Press %s to talk to merchants, craft, or visit the Bank. Open your Inventory with %s or check the Map with %s anytime." % [interact_g, inv_g, map_g],
		"Whenever you are ready for adventure—or after friends join on the couch with Options—head south through Adventurers' Gate to Sunlit Meadow!",
	]
	dialogue_ui.open_dialogue("Rowan", lines, "Main Zone Guide")


func _trigger_gameplay_autosave() -> void:
	if _in_title_screen or save_manager == null:
		return
	var locals: Array[CoopSession.PlayerProfile] = CoopSession.get_local_players()
	if locals.is_empty():
		return
	save_manager.trigger_auto_save(locals)


func _on_autosave_leveled_up(_pid: int, _lvl: int, _pts: int) -> void:
	_trigger_gameplay_autosave()


func _on_autosave_quest_updated(_qid: String, status: String, _prog: int, _targ: int) -> void:
	if status == "completed":
		_trigger_gameplay_autosave()


func _on_autosave_zone_changed(_pid: int, _zone: Terms.ZoneId, _sub: Terms.SubzoneId) -> void:
	_trigger_gameplay_autosave()


func _on_interior_door_prompt_changed(prompt_text: String) -> void:
	if hud == null:
		return
	if prompt_text.is_empty():
		hud.hide_interaction_prompt()
	else:
		var glyph: String = ControllerUIHelper.get_prompt("interact")
		hud.show_interaction_prompt("[%s] %s" % [glyph, prompt_text])


func _on_home_updated(player_id: int, plot_id: String, _action: String) -> void:
	if interior_manager == null or housing_system == null:
		return
	if plot_id != HousingSystem.STARTING_HOME_ID:
		return
	var prof: CoopSession.PlayerProfile = CoopSession.get_player(player_id)
	if prof != null:
		interior_manager.sync_starting_home(housing_system, prof)


func _on_hud_save_game() -> void:
	if save_manager == null:
		return
	var saved_ok: bool = true
	for p_prof: CoopSession.PlayerProfile in CoopSession.get_local_players():
		if not save_manager.save_character(p_prof):
			saved_ok = false
	if not save_manager.save_account():
		saved_ok = false
	if saved_ok:
		EventBus.notification_banner.emit("Game Saved", "Party progress & account bank saved.", Color(0.56, 0.90, 0.58))
	else:
		EventBus.notification_banner.emit("Save Failed", "Could not write save files.", Color(0.96, 0.42, 0.34))


func _on_debug_menu_requested() -> void:
	if debug_menu_ui == null:
		return
	if not debug_menu_ui.is_open():
		# If Start/Select briefly toggled pause or map within 150ms during combo, undo it cleanly
		if Time.get_ticks_msec() - _last_pause_toggle_msec <= 150 and WorldState.is_paused:
			WorldState.set_paused(false, 0)
		if map_ui != null and map_ui.is_open():
			map_ui.close_map()
		debug_menu_ui.open_debug()
	else:
		debug_menu_ui.close_debug()


func _on_input_map_requested(player_id: int) -> void:
	if _is_any_modal_open() or WorldState.is_paused:
		return
	if map_ui != null:
		var couch_only: bool = CoopSession.get_local_players().size() == CoopSession.get_player_count()
		map_ui.open_map(player_id, "zone", couch_only)


func _on_input_open_inventory(player_id: int) -> void:
	if _is_any_modal_open() or WorldState.is_paused:
		return
	if personal_menu_overlay != null:
		personal_menu_overlay.open_for_player(player_id, PersonalMenuOverlay.KIND_INVENTORY, 0)


func _on_input_open_character(player_id: int) -> void:
	if _is_any_modal_open() or WorldState.is_paused:
		return
	if personal_menu_overlay != null:
		personal_menu_overlay.open_for_player(player_id, PersonalMenuOverlay.KIND_CHARACTER, 0)


func _on_input_open_abilities(player_id: int) -> void:
	if _is_any_modal_open() or WorldState.is_paused:
		return
	if personal_menu_overlay != null:
		personal_menu_overlay.open_for_player(player_id, PersonalMenuOverlay.KIND_ABILITIES, 0)


func _on_personal_menu_item_action(_player_id: int, action_name: String, details: Dictionary) -> void:
	_on_inventory_item_action(action_name, details)


func _on_personal_menu_ability_updated(_player_id: int) -> void:
	if hud != null:
		hud.refresh_hud()


func _on_unassigned_join_requested(device_id: int) -> void:
	if _in_title_screen or _is_any_modal_open() or WorldState.is_paused:
		return
	if couch_join_panel == null:
		return
	var p0: CoopSession.PlayerProfile = CoopSession.get_player(0)
	var party_zone: Terms.ZoneId = p0.current_zone if p0 != null else Terms.ZoneId.MAIN_ZONE
	if party_zone != Terms.ZoneId.MAIN_ZONE:
		EventBus.notification_banner.emit(
			"Couch Join Unavailable",
			"Friends can only join the party in the Main Zone.",
			Color(0.95, 0.72, 0.34)
		)
		return
	if CoopSession.get_player_count() + couch_join_panel.get_open_count() >= CoopSession.max_players:
		EventBus.notification_banner.emit(
			"Party Full",
			"Maximum of %d players already in party." % CoopSession.max_players,
			Color(0.95, 0.62, 0.34)
		)
		return
	couch_join_panel.open_for_device(device_id, save_manager)


func _on_couch_guest_joined(device_id: int, guest_ref: RefCounted) -> void:
	if guest_ref == null or not (guest_ref is CoopSession.PlayerProfile):
		return
	var guest_prof: CoopSession.PlayerProfile = guest_ref as CoopSession.PlayerProfile
	var p0: CoopSession.PlayerProfile = CoopSession.get_player(0)
	var party_zone: Terms.ZoneId = p0.current_zone if p0 != null else Terms.ZoneId.MAIN_ZONE
	if party_zone != Terms.ZoneId.MAIN_ZONE:
		return
	guest_prof.player_id = CoopSession.get_next_available_player_id()
	guest_prof.is_local = true
	guest_prof.is_guest = true
	guest_prof.current_zone = Terms.ZoneId.MAIN_ZONE
	guest_prof.current_subzone = Terms.SubzoneId.SUNLIT_PLAZA
	if guest_prof.hp <= 0.0 or guest_prof.is_downed:
		guest_prof.is_downed = false
		guest_prof.hp = guest_prof.get_effective_max_hp()
		guest_prof.stamina = guest_prof.get_effective_max_stamina()
		guest_prof.mana = guest_prof.get_effective_max_mana()

	if not CoopSession.join_party(guest_prof, Terms.ZoneId.MAIN_ZONE):
		return
	CoopSession.reindex_local_slots()
	housing_system.ensure_starting_home(guest_prof)

	var anchor: Vector3 = Vector3(-2.0, 0.2, -2.0)
	if not player_nodes.is_empty() and is_instance_valid(player_nodes[0]):
		anchor = player_nodes[0].global_position
	var offset: Vector3 = Vector3(1.8 * float(guest_prof.local_slot), 0.0, 0.8)
	_spawn_single_player(guest_prof, anchor + offset)
	InputRouter.assign_device_to_player(guest_prof.player_id, device_id)
	sync_camera_targets()
	if personal_menu_overlay != null:
		personal_menu_overlay.relayout_all()
	if hud != null:
		hud.refresh_hud()
	if save_manager != null:
		save_manager.save_guest_character(guest_prof)
	EventBus.notification_banner.emit(
		"%s Joined!" % guest_prof.display_name,
		"Player %d joined as Guest (%s)." % [guest_prof.local_slot + 1, Terms.species_name(guest_prof.species)],
		Color(0.56, 0.90, 0.62)
	)


func leave_guest_player(player_id: int) -> bool:
	var prof: CoopSession.PlayerProfile = CoopSession.get_player(player_id)
	if prof == null or not prof.is_guest:
		return false
	var guest_name: String = prof.display_name
	if save_manager != null:
		save_manager.save_guest_character(prof)
	if personal_menu_overlay != null:
		personal_menu_overlay.close_for_player(player_id)

	var p_node: PlayerCharacter = get_player_node(player_id)
	if p_node != null and is_instance_valid(p_node):
		actor_map.erase(p_node.actor_id)
		_player_hitboxes.erase(player_id)
		ability_runners.erase(player_id)
		player_nodes.erase(p_node)
		p_node.queue_free()

	CoopSession.leave_party(player_id)
	InputRouter.unassign_player_device(player_id)
	sync_camera_targets()
	if personal_menu_overlay != null:
		personal_menu_overlay.relayout_all()
	if hud != null:
		hud.set_ability_runners(ability_runners)
		hud.refresh_hud()
	EventBus.notification_banner.emit(
		"%s Left Party" % guest_name,
		"Guest character saved.",
		Color(0.84, 0.82, 0.72)
	)
	return true


func _on_input_zoom_step(delta_zoom: float) -> void:
	if camera_rig != null:
		camera_rig.adjust_solo_zoom(delta_zoom)


func _on_debug_teleport_requested(world_pos: Vector3) -> void:
	if interior_manager != null and not interior_manager.get_current_building_id().is_empty():
		interior_manager.exit_current_building(true)
	_teleport_party_to(world_pos)


func _on_debug_interior_teleport_requested(building_id: String) -> void:
	if interior_manager != null:
		interior_manager.enter_building(building_id, true)


func _on_debug_exit_interior_requested() -> void:
	if interior_manager != null:
		interior_manager.exit_current_building(true)


func _on_debug_spawn_enemy(enemy_type: String, is_elite: bool) -> void:
	var anchor: Vector3 = Vector3(0.0, 0.2, 2.0)
	if not player_nodes.is_empty() and is_instance_valid(player_nodes[0]):
		var p0: PlayerCharacter = player_nodes[0]
		var f_dir: Vector3 = p0.get_facing_dir()
		if f_dir.length_squared() < 0.01:
			f_dir = Vector3(0.0, 0.0, -1.0)
		var side: Vector3 = Vector3(-f_dir.z, 0.0, f_dir.x) * float((_debug_enemies.size() % 3) - 1) * 1.4
		anchor = p0.global_position + f_dir * 3.5 + side
	var enemy: EnemyBase = EnemyBase.new()
	var e_id: String = "debug_%s_%d" % [enemy_type, Time.get_ticks_msec()]
	enemy.name = "DebugEnemy_" + e_id
	enemy.enemy_type = enemy_type
	enemy.enemy_id = e_id
	enemy.is_objective_target = false
	enemy.is_story_boss = false
	enemy.position = anchor
	enemies_container.add_child(enemy)
	enemy.configure(enemy_type, e_id, false, is_elite)
	if is_instance_valid(enemy) and not enemy.is_queued_for_deletion():
		_wire_enemy_node(enemy)
		_debug_enemies.append(enemy)


func _on_debug_clear_enemies() -> void:
	if world_root != null:
		for child: Node in world_root.get_children():
			if child is CombatProjectile:
				var proj: CombatProjectile = child as CombatProjectile
				if proj.owner_actor == null or not is_instance_valid(proj.owner_actor) or proj.owner_actor in _debug_enemies:
					proj.queue_free()
	for en: EnemyBase in _debug_enemies:
		if is_instance_valid(en):
			actor_map.erase(en.actor_id)
			_enemy_hitboxes.erase(en.actor_id)
			enemy_nodes.erase(en)
			en.queue_free()
	_debug_enemies.clear()


func _on_debug_couch_player_count(target_count: int) -> void:
	var anchor: Vector3 = Vector3(-2.0, 0.2, -2.0)
	if not player_nodes.is_empty() and is_instance_valid(player_nodes[0]):
		anchor = player_nodes[0].global_position
	var cur_zone: Terms.ZoneId = Terms.ZoneId.MAIN_ZONE
	var cur_sub: Terms.SubzoneId = Terms.SubzoneId.SUNLIT_PLAZA
	var p0_old: CoopSession.PlayerProfile = CoopSession.get_player(0)
	if p0_old != null:
		cur_zone = p0_old.current_zone
		cur_sub = p0_old.current_subzone

	for old_p: PlayerCharacter in player_nodes:
		if is_instance_valid(old_p):
			actor_map.erase(old_p.actor_id)
			_player_hitboxes.erase(old_p.player_id)
			ability_runners.erase(old_p.player_id)
			old_p.queue_free()
	player_nodes.clear()

	CoopSession.set_couch_player_count(target_count)
	var spawns: Array[Vector3] = []
	for i: int in range(target_count):
		var prof: CoopSession.PlayerProfile = CoopSession.get_player(i)
		if prof != null:
			prof.current_zone = cur_zone
			prof.current_subzone = cur_sub
			housing_system.ensure_starting_home(prof)
		spawns.append(anchor + Vector3(-1.2 + float(i) * 2.2, 0.0, 0.0))

	_spawn_players(spawns)
	sync_camera_targets()
	if hud != null:
		hud.refresh_hud()


func _on_debug_toggle_split_camera_test() -> void:
	if player_nodes.size() < 2:
		_on_debug_couch_player_count(2)
	_split_cam_test_active = not _split_cam_test_active
	var center: Vector3 = player_nodes[0].global_position if not player_nodes.is_empty() and is_instance_valid(player_nodes[0]) else Vector3(0.0, 0.2, 0.0)
	for i: int in range(player_nodes.size()):
		var p: PlayerCharacter = player_nodes[i]
		if not is_instance_valid(p):
			continue
		p.velocity = Vector3.ZERO
		if _split_cam_test_active:
			var angle: float = float(i) * (TAU / maxf(2.0, float(player_nodes.size())))
			p.global_position = center + Vector3(cos(angle) * 10.5, 0.0, sin(angle) * 10.5)
		else:
			p.global_position = center + Vector3(-1.4 + float(i) * 2.4, 0.0, 0.0)
		zone_manager.update_player_location(p.player_id, p.global_position)
	if camera_rig != null:
		for _step: int in range(30):
			camera_rig.update_camera(0.05)
