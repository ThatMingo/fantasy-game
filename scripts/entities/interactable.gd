class_name Interactable
extends Node3D
## World interactables: treasure_chest, fast_travel_wagon, dropped_item, and
## training_dummy (which implements the NEUTRAL Actor combat interface).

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
var _visual_root: Node3D = null
var _chest_lid: Node3D = null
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
		_visual_root.queue_free()
	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	add_child(_visual_root)
	_chest_lid = null
	_dummy_body = null

	var wood_mat: StandardMaterial3D = MeshFactory.make_wood_material(Color(0.50, 0.34, 0.20))
	var gold_mat: StandardMaterial3D = MeshFactory.make_matte_material(Color(0.92, 0.76, 0.30), 0.35, 0.45)

	match interactable_type:
		"treasure_chest":
			display_name = "Treasure Chest"
			var base: MeshInstance3D = MeshFactory.make_mesh_instance(
				MeshFactory.create_box(Vector3(0.86, 0.42, 0.58)),
				wood_mat,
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
				wood_mat,
				"ChestLid"
			)
			lid_box.position = Vector3(0.0, 0.10, -0.29)
			_chest_lid.add_child(lid_box)

			var clasp: MeshInstance3D = MeshFactory.make_mesh_instance(
				MeshFactory.create_box(Vector3(0.14, 0.14, 0.06)),
				gold_mat,
				"ChestClasp"
			)
			clasp.position = Vector3(0.0, 0.02, -0.59)
			_chest_lid.add_child(clasp)
		"fast_travel_wagon":
			display_name = "Caravan Wagon"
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

			var wheel_mat: StandardMaterial3D = MeshFactory.make_wood_material(Color(0.32, 0.22, 0.14))
			for wx: float in [-0.80, 0.80]:
				for wz: float in [-0.72, 0.72]:
					var wheel: MeshInstance3D = MeshFactory.make_mesh_instance(
						MeshFactory.create_cylinder(0.32, 0.32, 0.10, 10),
						wheel_mat,
						"Wheel"
					)
					wheel.position = Vector3(wx, 0.32, wz)
					wheel.rotation_degrees = Vector3(0.0, 0.0, 90.0)
					_visual_root.add_child(wheel)
		"dropped_item":
			display_name = str(loot_data.get("name", "Dropped Item"))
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
			var post: MeshInstance3D = MeshFactory.make_mesh_instance(
				MeshFactory.create_cylinder(0.07, 0.09, 1.15, 6),
				wood_mat,
				"DummyPost"
			)
			post.position = Vector3(0.0, 0.57, 0.0)
			_visual_root.add_child(post)

			_dummy_body = Node3D.new()
			_dummy_body.name = "DummyBody"
			_dummy_body.position = Vector3(0.0, 0.55, 0.0)
			_visual_root.add_child(_dummy_body)

			var straw_mat: StandardMaterial3D = MeshFactory.make_matte_material(Color(0.84, 0.72, 0.44), 0.92, 0.0)
			var torso: MeshInstance3D = MeshFactory.make_mesh_instance(
				MeshFactory.create_capsule(0.24, 0.52, 8, 4),
				straw_mat,
				"DummyTorso"
			)
			torso.position = Vector3(0.0, 0.32, 0.0)
			_dummy_body.add_child(torso)

			var crossbar: MeshInstance3D = MeshFactory.make_mesh_instance(
				MeshFactory.create_box(Vector3(0.88, 0.08, 0.08)),
				wood_mat,
				"DummyArms"
			)
			crossbar.position = Vector3(0.0, 0.44, 0.0)
			_dummy_body.add_child(crossbar)

			var head: MeshInstance3D = MeshFactory.make_mesh_instance(
				MeshFactory.create_sphere(0.20, 8, 6),
				straw_mat,
				"DummyHead"
			)
			head.position = Vector3(0.0, 0.74, 0.0)
			_dummy_body.add_child(head)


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
			if _chest_lid != null:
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
