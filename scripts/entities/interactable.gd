class_name Interactable
extends Node3D
## World interactables backed by Kenney 3D models with warm interaction
## highlight rings & prompt anchors: treasure_chest, bank_chest,
## personal_storage, fast_travel_wagon, dropped_item, crafting_anvil,
## stitching_counter, merchant_counter, guild_board, home_door, species_mirror,
## quest_object, quest_monument, story_monument, and training_dummy.

signal interacted(interactable: Node3D, player: PlayerCharacter)
signal fast_travel_requested(player: PlayerCharacter, destination_point_id: String, destination_pos: Vector3)

@export var interactable_type: String = "treasure_chest"
@export var interactable_id: String = ""
@export var display_name: String = "Treasure Chest"
@export var point_id: String = ""
@export var loot_data: Dictionary = {}

var actor_id: int = 2000
var team: Terms.Team = Terms.Team.NEUTRAL

var interact_area: Area3D = null
var prompt_anchor: Node3D = null
var _visual_root: Node3D = null
var _highlight_ring: MeshInstance3D = null
var _highlight_material: StandardMaterial3D = null
var _chest_lid: Node3D = null
var _chest_anim: AnimationPlayer = null
var _dummy_body: Node3D = null
var _opened: bool = false
var _dummy_hp: float = 100.0
var _dummy_max_hp: float = 100.0
var _dummy_wobble_timer: float = 0.0
var _dummy_reset_timer: float = 0.0
var _bob_time: float = 0.0


func _ready() -> void:
	add_to_group("interactables")
	actor_id = int(abs(get_instance_id()) % 100000) + 2000
	_ensure_area()
	configure(interactable_type, interactable_id, loot_data, point_id)


func configure(
	p_type: String,
	p_id: String = "",
	p_loot: Dictionary = {},
	p_point_id: String = ""
) -> void:
	interactable_type = p_type
	if not p_id.is_empty():
		interactable_id = p_id
	elif interactable_id.is_empty():
		interactable_id = "%s_%d" % [interactable_type, actor_id]

	point_id = p_point_id
	if not p_loot.is_empty():
		loot_data = p_loot.duplicate(true)
	elif loot_data.is_empty() and interactable_type == "treasure_chest":
		loot_data = {
			"id": "meadow_charm",
			"name": "Sunlit Charm",
			"type": "gear",
			"rarity": int(Terms.GearRarity.RARE),
			"gold": 25,
			"xp": 20,
		}

	_build_visual()


func get_prompt_anchor_position() -> Vector3:
	if prompt_anchor != null:
		return prompt_anchor.global_position
	return global_position + Vector3(0.0, 1.35, 0.0)


func set_highlight_active(enabled: bool, color: Color = Color(1.0, 0.80, 0.34)) -> void:
	if _highlight_ring != null:
		_highlight_ring.visible = enabled
	if _highlight_material != null:
		_highlight_material.albedo_color = Color(color.r, color.g, color.b, 0.55)
		_highlight_material.emission = color


func _ensure_area() -> void:
	if interact_area != null:
		return
	interact_area = Area3D.new()
	interact_area.name = "InteractArea"
	interact_area.collision_layer = Terms.LAYER_INTERACTABLE
	interact_area.collision_mask = Terms.LAYER_PLAYER
	add_child(interact_area)

	var col: CollisionShape3D = CollisionShape3D.new()
	col.name = "AreaShape"
	var sphere: SphereShape3D = SphereShape3D.new()
	sphere.radius = 2.0
	col.shape = sphere
	col.position = Vector3(0.0, 0.6, 0.0)
	interact_area.add_child(col)


func _build_visual() -> void:
	if _visual_root != null:
		remove_child(_visual_root)
		_visual_root.queue_free()
	if _highlight_ring != null:
		remove_child(_highlight_ring)
		_highlight_ring.queue_free()
	if prompt_anchor != null:
		remove_child(prompt_anchor)
		prompt_anchor.queue_free()

	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	add_child(_visual_root)
	_chest_lid = null
	_chest_anim = null
	_dummy_body = null
	_highlight_ring = null
	_highlight_material = null

	var wood_mat: StandardMaterial3D = MeshFactory.make_wood_material(Color(0.50, 0.34, 0.20))
	var gold_mat: StandardMaterial3D = MeshFactory.make_matte_material(Color(0.92, 0.76, 0.30), 0.35, 0.45)
	var ring_radius: float = 0.62
	var ring_color: Color = Color(1.0, 0.80, 0.34)

	match interactable_type:
		"treasure_chest":
			display_name = "Treasure Chest"
			var chest_prop: Node3D = KenneyAssets.instantiate("kenney_mini-dungeon", "chest.glb", 1.75, 0.0, true)
			if not bool(chest_prop.get_meta("missing_model", false)):
				_visual_root.add_child(chest_prop)
				_chest_anim = KenneyAssets.find_animation_player(chest_prop)
			else:
				chest_prop.queue_free()
				_build_fallback_chest(wood_mat, gold_mat)

		"bank_chest":
			display_name = "Shared Bank Vault"
			ring_radius = 0.75
			ring_color = Color(1.0, 0.84, 0.28)
			var bank_prop: Node3D = KenneyAssets.instantiate("kenney_platformer-kit", "chest.glb", 1.95, 0.0, true)
			if not bool(bank_prop.get_meta("missing_model", false)):
				KenneyAssets.tint_materials(bank_prop, Color(0.96, 0.78, 0.28), 0.35)
				_visual_root.add_child(bank_prop)
			else:
				bank_prop.queue_free()
				_build_fallback_chest(MeshFactory.make_matte_material(Color(0.32, 0.34, 0.42), 0.55, 0.45), gold_mat)

		"personal_storage":
			display_name = "Personal Storage"
			var storage_prop: Node3D = KenneyAssets.instantiate("kenney_mini-dungeon", "chest.glb", 1.65, 0.0, true)
			if not bool(storage_prop.get_meta("missing_model", false)):
				KenneyAssets.tint_materials(storage_prop, Color(0.86, 0.62, 0.38), 0.25)
				_visual_root.add_child(storage_prop)
			else:
				storage_prop.queue_free()
				_build_fallback_chest(wood_mat, gold_mat)

		"fast_travel_wagon":
			display_name = "Caravan Wagon"
			ring_radius = 1.45
			ring_color = Color(0.60, 0.88, 1.0)
			var wagon_prop: Node3D = KenneyAssets.instantiate("kenney_fantasy-town-kit_2.0", "cart-high.glb", 1.95, 0.0, true)
			if not bool(wagon_prop.get_meta("missing_model", false)):
				_visual_root.add_child(wagon_prop)
				var lantern_prop: Node3D = KenneyAssets.instantiate("kenney_fantasy-town-kit_2.0", "lantern.glb", 1.25, 0.0, true)
				if not bool(lantern_prop.get_meta("missing_model", false)):
					lantern_prop.position = Vector3(1.45, 0.0, 1.45)
					_visual_root.add_child(lantern_prop)
				else:
					lantern_prop.queue_free()
			else:
				wagon_prop.queue_free()
				_build_fallback_wagon(wood_mat)

		"dropped_item":
			display_name = str(loot_data.get("name", "Dropped Item"))
			ring_radius = 0.36
			var ltype: String = str(loot_data.get("type", ""))
			var drop_pack: String = "kenney_platformer-kit"
			var drop_file: String = "jewel.glb"
			var drop_scale: float = 1.25
			if ltype == "potion" or ltype == "consumable":
				drop_pack = "kenney_mini-dungeon"
				drop_file = "potion.glb"
				drop_scale = 1.35
			elif ltype == "gold" or ltype == "currency":
				drop_file = "coin-gold.glb"
				drop_scale = 1.35
			elif ltype == "material" or ltype == "ingredient":
				drop_file = "crate-item.glb"
				drop_scale = 0.85

			var drop_prop: Node3D = KenneyAssets.instantiate(drop_pack, drop_file, drop_scale, 0.0, true)
			if not bool(drop_prop.get_meta("missing_model", false)):
				drop_prop.position = Vector3(0.0, 0.14, 0.0)
				_visual_root.add_child(drop_prop)
			else:
				drop_prop.queue_free()
				var pouch_mat: StandardMaterial3D = MeshFactory.make_emissive_material(Color(0.96, 0.80, 0.36), 0.7, 0.5)
				var orb: MeshInstance3D = MeshFactory.make_mesh_instance(
					MeshFactory.create_sphere(0.22, 8, 6),
					pouch_mat,
					"DroppedLoot"
				)
				orb.position = Vector3(0.0, 0.28, 0.0)
				_visual_root.add_child(orb)

		"training_dummy":
			display_name = "Training Dummy"
			team = Terms.Team.NEUTRAL
			ring_radius = 0.65
			var post: MeshInstance3D = MeshFactory.make_mesh_instance(
				MeshFactory.create_cylinder(0.07, 0.09, 0.95, 6),
				wood_mat,
				"DummyPost"
			)
			post.position = Vector3(0.0, 0.47, 0.0)
			_visual_root.add_child(post)

			_dummy_body = Node3D.new()
			_dummy_body.name = "DummyBody"
			_dummy_body.position = Vector3(0.0, 0.42, 0.0)
			_visual_root.add_child(_dummy_body)

			var target_prop: Node3D = KenneyAssets.instantiate("kenney_mini-forest_1.0", "target.glb", 1.75, 0.0, true)
			if not bool(target_prop.get_meta("missing_model", false)):
				_dummy_body.add_child(target_prop)
			else:
				target_prop.queue_free()
				var straw_mat: StandardMaterial3D = MeshFactory.make_matte_material(Color(0.84, 0.72, 0.44), 0.92, 0.0)
				var torso: MeshInstance3D = MeshFactory.make_mesh_instance(
					MeshFactory.create_capsule(0.24, 0.52, 8, 4),
					straw_mat,
					"DummyTorso"
				)
				torso.position = Vector3(0.0, 0.36, 0.0)
				_dummy_body.add_child(torso)

		"crafting_anvil":
			display_name = "Artisan Workbench"
			ring_radius = 0.80
			var rack_prop: Node3D = KenneyAssets.instantiate("kenney_mini-arena", "weapon-rack.glb", 1.70, 0.0, true)
			if not bool(rack_prop.get_meta("missing_model", false)):
				rack_prop.position = Vector3(-0.35, 0.0, -0.25)
				_visual_root.add_child(rack_prop)
			else:
				rack_prop.queue_free()
			var iron_mat: StandardMaterial3D = MeshFactory.make_matte_material(Color(0.26, 0.28, 0.34), 0.45, 0.65)
			var anvil_base: MeshInstance3D = MeshFactory.make_mesh_instance(
				MeshFactory.create_box(Vector3(0.62, 0.36, 0.38)),
				wood_mat,
				"AnvilBlock"
			)
			anvil_base.position = Vector3(0.25, 0.18, 0.12)
			_visual_root.add_child(anvil_base)
			var anvil_top: MeshInstance3D = MeshFactory.make_mesh_instance(
				MeshFactory.create_box(Vector3(0.74, 0.24, 0.32)),
				iron_mat,
				"AnvilHorn"
			)
			anvil_top.position = Vector3(0.25, 0.48, 0.12)
			_visual_root.add_child(anvil_top)

		"stitching_counter":
			display_name = "Stitching Counter"
			ring_radius = 0.85
			var cloth_prop: Node3D = KenneyAssets.instantiate("kenney_mini-shop_2.1", "clothing-table.glb", 1.55, 0.0, true)
			if not bool(cloth_prop.get_meta("missing_model", false)):
				_visual_root.add_child(cloth_prop)
			else:
				cloth_prop.queue_free()
				var counter: MeshInstance3D = MeshFactory.make_mesh_instance(
					MeshFactory.create_box(Vector3(1.2, 0.85, 0.65)),
					wood_mat,
					"CounterFallback"
				)
				counter.position = Vector3(0.0, 0.425, 0.0)
				_visual_root.add_child(counter)

		"merchant_counter":
			display_name = "Merchant Counter"
			ring_radius = 0.82
			var reg_prop: Node3D = KenneyAssets.instantiate("kenney_mini-shop_2.1", "cash-register.glb", 1.35, 0.0, true)
			if not bool(reg_prop.get_meta("missing_model", false)):
				_visual_root.add_child(reg_prop)
			else:
				reg_prop.queue_free()
				var m_box: MeshInstance3D = MeshFactory.make_mesh_instance(
					MeshFactory.create_box(Vector3(1.0, 0.85, 0.6)),
					wood_mat,
					"MerchantFallback"
				)
				m_box.position = Vector3(0.0, 0.425, 0.0)
				_visual_root.add_child(m_box)

		"guild_board":
			display_name = "Guild Contract Board"
			ring_radius = 0.78
			var sign_prop: Node3D = KenneyAssets.instantiate("kenney_platformer-kit", "sign.glb", 2.05, 0.0, true)
			if not bool(sign_prop.get_meta("missing_model", false)):
				_visual_root.add_child(sign_prop)
			else:
				sign_prop.queue_free()
				var board: MeshInstance3D = MeshFactory.make_mesh_instance(
					MeshFactory.create_box(Vector3(1.1, 1.25, 0.14)),
					wood_mat,
					"GuildBoardFallback"
				)
				board.position = Vector3(0.0, 0.75, 0.0)
				_visual_root.add_child(board)

		"home_door", "door":
			display_name = "Home Door"
			ring_radius = 0.82
			var door_prop: Node3D = KenneyAssets.instantiate("kenney_castle-kit", "door.glb", 2.4, 90.0, true)
			if not bool(door_prop.get_meta("missing_model", false)):
				_visual_root.add_child(door_prop)
			else:
				door_prop.queue_free()
				var d_frame: MeshInstance3D = MeshFactory.make_mesh_instance(
					MeshFactory.create_box(Vector3(1.05, 1.75, 0.18)),
					wood_mat,
					"DoorFallback"
				)
				d_frame.position = Vector3(0.0, 0.88, 0.0)
				_visual_root.add_child(d_frame)

		"species_mirror":
			display_name = "Species Mirror"
			ring_radius = 0.75
			ring_color = Color(0.76, 0.88, 1.0)
			var frame: MeshInstance3D = MeshFactory.make_mesh_instance(
				MeshFactory.create_box(Vector3(0.92, 1.55, 0.12)),
				gold_mat,
				"MirrorFrame"
			)
			frame.position = Vector3(0.0, 0.85, 0.0)
			_visual_root.add_child(frame)
			var glass_mat: StandardMaterial3D = MeshFactory.make_emissive_material(Color(0.72, 0.88, 0.98), 0.75, 0.08)
			var glass: MeshInstance3D = MeshFactory.make_mesh_instance(
				MeshFactory.create_box(Vector3(0.74, 1.32, 0.14)),
				glass_mat,
				"MirrorGlass"
			)
			glass.position = Vector3(0.0, 0.85, 0.0)
			_visual_root.add_child(glass)

		"quest_object":
			display_name = "Supply Crate"
			var crate_prop: Node3D = KenneyAssets.instantiate("kenney_platformer-kit", "crate-item.glb", 1.65, 0.0, true)
			if not bool(crate_prop.get_meta("missing_model", false)):
				_visual_root.add_child(crate_prop)
			else:
				crate_prop.queue_free()
				var c_box: MeshInstance3D = MeshFactory.make_mesh_instance(
					MeshFactory.create_box(Vector3(0.8, 0.8, 0.8)),
					wood_mat,
					"CrateFallback"
				)
				c_box.position = Vector3(0.0, 0.4, 0.0)
				_visual_root.add_child(c_box)

		"quest_monument", "story_monument":
			display_name = "Ancient Shrine" if interactable_type == "story_monument" else "Ancient Relic"
			ring_radius = 0.90
			ring_color = Color(0.56, 0.92, 0.72)
			var statue_prop: Node3D = KenneyAssets.instantiate("kenney_mini-arena", "statue.glb", 1.35, 0.0, true)
			if not bool(statue_prop.get_meta("missing_model", false)):
				_visual_root.add_child(statue_prop)
			else:
				statue_prop.queue_free()
				var pillar: MeshInstance3D = MeshFactory.make_mesh_instance(
					MeshFactory.create_cylinder(0.32, 0.40, 1.5, 8),
					MeshFactory.make_stone_material(),
					"ShrineFallback"
				)
				pillar.position = Vector3(0.0, 0.75, 0.0)
				_visual_root.add_child(pillar)

		_:
			display_name = interactable_type.capitalize()
			var prop: Node3D = KenneyAssets.instantiate("kenney_mini-dungeon", "barrel.glb", 1.4, 0.0, true)
			if not bool(prop.get_meta("missing_model", false)):
				_visual_root.add_child(prop)
			else:
				prop.queue_free()

	_build_highlight_ring(ring_radius, ring_color)
	_build_prompt_anchor()


func _build_fallback_chest(body_mat: Material, clasp_mat: Material) -> void:
	var base: MeshInstance3D = MeshFactory.make_mesh_instance(
		MeshFactory.create_box(Vector3(0.86, 0.42, 0.58)),
		body_mat,
		"ChestBase"
	)
	base.position = Vector3(0.0, 0.21, 0.0)
	_visual_root.add_child(base)

	_chest_lid = Node3D.new()
	_chest_lid.name = "ChestLidPivot"
	_chest_lid.position = Vector3(0.0, 0.42, 0.29)
	_visual_root.add_child(_chest_lid)

	var lid_box: MeshInstance3D = MeshFactory.make_mesh_instance(
		MeshFactory.create_box(Vector3(0.88, 0.20, 0.60)),
		body_mat,
		"ChestLid"
	)
	lid_box.position = Vector3(0.0, 0.10, -0.29)
	_chest_lid.add_child(lid_box)

	var clasp: MeshInstance3D = MeshFactory.make_mesh_instance(
		MeshFactory.create_box(Vector3(0.14, 0.14, 0.06)),
		clasp_mat,
		"ChestClasp"
	)
	clasp.position = Vector3(0.0, 0.02, -0.59)
	_chest_lid.add_child(clasp)


func _build_fallback_wagon(wood_mat: StandardMaterial3D) -> void:
	var bed: MeshInstance3D = MeshFactory.make_mesh_instance(
		MeshFactory.create_box(Vector3(1.5, 0.45, 2.2)),
		wood_mat,
		"WagonBed"
	)
	bed.position = Vector3(0.0, 0.55, 0.0)
	_visual_root.add_child(bed)

	var canopy_mat: StandardMaterial3D = MeshFactory.make_matte_material(Color(0.92, 0.87, 0.76), 0.9, 0.0)
	var canopy: MeshInstance3D = MeshFactory.make_mesh_instance(
		MeshFactory.create_prism_roof(1.55, 0.85, 2.15),
		canopy_mat,
		"WagonCanopy"
	)
	canopy.position = Vector3(0.0, 0.78, 0.0)
	_visual_root.add_child(canopy)


func _build_highlight_ring(radius: float, color: Color) -> void:
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = maxf(0.20, radius - 0.06)
	torus.outer_radius = radius
	torus.rings = 20
	torus.ring_segments = 6

	_highlight_material = StandardMaterial3D.new()
	_highlight_material.albedo_color = Color(color.r, color.g, color.b, 0.42)
	_highlight_material.emission_enabled = true
	_highlight_material.emission = color
	_highlight_material.emission_energy_multiplier = 0.65
	_highlight_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_highlight_material.roughness = 0.45

	_highlight_ring = MeshFactory.make_mesh_instance(
		torus,
		_highlight_material,
		"InteractHighlightRing",
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	_highlight_ring.position = Vector3(0.0, 0.03, 0.0)
	_highlight_ring.scale = Vector3(1.0, 0.18, 1.0)
	add_child(_highlight_ring)


func _build_prompt_anchor() -> void:
	prompt_anchor = Node3D.new()
	prompt_anchor.name = "PromptAnchor"
	var aabb: AABB = KenneyAssets.compute_local_aabb(_visual_root)
	var top_y: float = aabb.position.y + aabb.size.y if aabb.size != Vector3.ZERO else 1.0
	prompt_anchor.position = Vector3(0.0, maxf(1.0, top_y + 0.32), 0.0)
	add_child(prompt_anchor)


func _process(delta: float) -> void:
	if WorldState.is_paused:
		return
	if interactable_type == "dropped_item" and _visual_root != null:
		_bob_time += delta
		_visual_root.position.y = sin(_bob_time * 3.2) * 0.06
		_visual_root.rotation.y += delta * 1.6
	elif interactable_type == "training_dummy":
		if _dummy_wobble_timer > 0.0 and _dummy_body != null:
			_dummy_wobble_timer = maxf(0.0, _dummy_wobble_timer - delta)
			_dummy_body.rotation_degrees.z = sin(_dummy_wobble_timer * 28.0) * 18.0 * (_dummy_wobble_timer / 0.35)
		elif _dummy_body != null:
			_dummy_body.rotation_degrees.z = 0.0
		if _dummy_reset_timer > 0.0:
			_dummy_reset_timer -= delta
			if _dummy_reset_timer <= 0.0:
				_dummy_hp = _dummy_max_hp


func interact(player: PlayerCharacter) -> void:
	if player == null or player.profile == null:
		return

	match interactable_type:
		"treasure_chest":
			if _opened:
				EventBus.popup_dialogue_requested.emit(
					interactable_id,
					display_name,
					"This chest has already been opened.",
					global_position + Vector3(0.0, 1.0, 0.0)
				)
				return
			_opened = true
			if _chest_anim != null and _chest_anim.has_animation("open"):
				_chest_anim.play("open")
			elif _chest_lid != null:
				_chest_lid.rotation_degrees.x = 68.0
			CoopSession.award_personal_loot(player.player_id, loot_data)
			EventBus.sfx_requested.emit("chest", global_position)
			EventBus.notification_banner.emit(
				"Treasure Found!",
				"%s claimed %s" % [player.profile.display_name, str(loot_data.get("name", "Treasure"))],
				Color(0.98, 0.78, 0.28)
			)
		"fast_travel_wagon":
			_handle_fast_travel(player)
		"dropped_item":
			CoopSession.award_personal_loot(player.player_id, loot_data)
			EventBus.sfx_requested.emit("chest", global_position)
			interacted.emit(self, player)
			queue_free()
			return
		"training_dummy":
			EventBus.popup_dialogue_requested.emit(
				interactable_id,
				display_name,
				"Strike me with basic attacks, Active Abilities, or Ability Synergies! (No risk, no rewards.)",
				global_position + Vector3(0.0, 1.45, 0.0)
			)

	interacted.emit(self, player)


func _handle_fast_travel(player: PlayerCharacter) -> void:
	var all_points: Array[WorldState.FastTravelPointDef] = WorldState.get_all_fast_travel_points()
	var unlocked_dests: Array[WorldState.FastTravelPointDef] = []
	for pt: WorldState.FastTravelPointDef in all_points:
		if pt.id in player.profile.discovered_fast_travel:
			unlocked_dests.append(pt)

	if unlocked_dests.size() <= 1:
		EventBus.popup_dialogue_requested.emit(
			interactable_id,
			"Caravan Driver",
			"Discover Caravan Camp in Sunlit Meadow to unlock Fast Travel between camps!",
			global_position + Vector3(0.0, 1.6, 0.0)
		)
		return

	# Pick the next unlocked Fast Travel Point that isn't the current wagon's point_id
	var destination: WorldState.FastTravelPointDef = unlocked_dests[0]
	for pt: WorldState.FastTravelPointDef in unlocked_dests:
		if pt.id != point_id:
			destination = pt
			break

	fast_travel_requested.emit(player, destination.id, destination.position)
	EventBus.notification_banner.emit(
		"Fast Travel",
		"Caravan riding to %s" % destination.display_name,
		Color(0.56, 0.86, 0.96)
	)


# ---------------------------------------------------------------------------
# Actor Combat Contract (used when interactable_type == "training_dummy")
# ---------------------------------------------------------------------------

func get_combat_stats() -> Dictionary:
	return {
		"attributes": {},
		"defense": 0.0,
		"evasion": 0.0,
		"crit_chance": 0.0,
		"crit_damage": 0.0,
		"attack_speed": 1.0,
	}


func is_blocking() -> bool:
	return false


func is_parry_window() -> bool:
	return false


func is_invulnerable() -> bool:
	return interactable_type != "training_dummy"


func is_downed() -> bool:
	return false


func get_facing_dir() -> Vector3:
	return Vector3(0.0, 0.0, 1.0)


func apply_damage_result(result: CombatTypes.DamageResult, _packet: CombatTypes.DamagePacket = null) -> void:
	if interactable_type != "training_dummy" or result == null:
		return
	if result.final_amount > 0.0:
		_dummy_hp = maxf(1.0, _dummy_hp - result.final_amount)
		_dummy_wobble_timer = 0.35
		_dummy_reset_timer = 3.0


func apply_heal(_amount: float, _source_player_id: int = -1) -> void:
	if interactable_type == "training_dummy":
		_dummy_hp = _dummy_max_hp


func apply_stagger(_duration: float) -> void:
	if interactable_type == "training_dummy":
		_dummy_wobble_timer = 0.35


func apply_knockback(_impulse: Vector3) -> void:
	if interactable_type == "training_dummy":
		_dummy_wobble_timer = 0.35


func set_speed_multiplier(_mult: float) -> void:
	pass


func set_confused(_confused: bool) -> void:
	pass
