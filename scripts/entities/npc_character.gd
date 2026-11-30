class_name NPCCharacter
extends StaticBody3D
## Cozy animal NPC supporting townsfolk, merchant potion refills (cheaper in
## safe zones), and guild_steward popup dialogue interactions.

signal npc_interacted(npc: Node3D, player: PlayerCharacter)

@export var npc_id: String = "npc_townsfolk"
@export var display_name: String = "Bram"
@export var npc_role: String = "townsfolk"
@export var species: Terms.SpeciesId = Terms.SpeciesId.BEAR
@export var tunic_color: Color = Color(0.42, 0.36, 0.28)
@export var accent_color: Color = Color(0.84, 0.56, 0.26)
@export var dialogue_lines: Array[String] = []

var visual: AnimalVisual = null
var interact_area: Area3D = null
var _dialogue_index: int = 0
var _look_target: Node3D = null


func _ready() -> void:
	collision_layer = Terms.LAYER_INTERACTABLE | Terms.LAYER_WORLD
	collision_mask = 0
	add_to_group("interactables")
	add_to_group("npcs")
	_ensure_physics_and_area()
	configure(npc_id, display_name, npc_role, species, dialogue_lines)


func configure(
	p_npc_id: String,
	p_name: String,
	p_role: String = "townsfolk",
	p_species: Terms.SpeciesId = Terms.SpeciesId.BEAR,
	p_lines: Array[String] = [],
	p_tunic: Color = Color(0.42, 0.36, 0.28),
	p_accent: Color = Color(0.84, 0.56, 0.26)
) -> void:
	npc_id = p_npc_id
	display_name = p_name
	npc_role = p_role
	species = p_species
	tunic_color = p_tunic
	accent_color = p_accent
	if not p_lines.is_empty():
		dialogue_lines = p_lines.duplicate()
	elif dialogue_lines.is_empty():
		dialogue_lines = _default_lines_for_role(npc_role)

	if visual == null:
		visual = AnimalVisual.new()
		visual.name = "AnimalVisual"
		add_child(visual)

	visual.setup_species(species, tunic_color, accent_color, false)
	if npc_role == "guild_steward":
		visual.set_weapon("gale_staff")
	else:
		visual.set_weapon("")


func _ensure_physics_and_area() -> void:
	if get_node_or_null("CollisionShape3D") == null:
		var body_col: CollisionShape3D = CollisionShape3D.new()
		body_col.name = "CollisionShape3D"
		var cap: CapsuleShape3D = CapsuleShape3D.new()
		cap.radius = 0.36
		cap.height = 1.24
		body_col.shape = cap
		body_col.position = Vector3(0.0, 0.62, 0.0)
		add_child(body_col)

	if interact_area == null:
		interact_area = Area3D.new()
		interact_area.name = "InteractArea"
		interact_area.collision_layer = Terms.LAYER_INTERACTABLE
		interact_area.collision_mask = Terms.LAYER_PLAYER
		add_child(interact_area)

		var area_col: CollisionShape3D = CollisionShape3D.new()
		area_col.name = "AreaShape"
		var sphere: SphereShape3D = SphereShape3D.new()
		sphere.radius = 2.2
		area_col.shape = sphere
		area_col.position = Vector3(0.0, 0.7, 0.0)
		interact_area.add_child(area_col)


func _process(delta: float) -> void:
	if visual == null or WorldState.is_paused:
		return
	_look_target = _find_nearest_player()
	if _look_target != null:
		var to_p: Vector3 = _look_target.global_position - global_position
		to_p.y = 0.0
		if to_p.length_squared() > 0.05:
			var target_yaw: float = atan2(-to_p.x, -to_p.z)
			visual.rotation.y = lerp_angle(visual.rotation.y, target_yaw, clampf(delta * 5.0, 0.0, 1.0))

	visual.update_animation(delta, {
		"speed_ratio": 0.0,
		"is_sprinting": false,
		"is_blocking": false,
		"is_downed": false,
	})


func interact(player: PlayerCharacter) -> void:
	if player == null or player.profile == null:
		return
	if visual != null:
		var to_p: Vector3 = player.global_position - global_position
		to_p.y = 0.0
		if to_p.length_squared() > 0.04:
			visual.rotation.y = atan2(-to_p.x, -to_p.z)
		visual.play_interact_wave()

	var line: String = ""
	if npc_role == "merchant":
		line = _handle_merchant_refill(player)
	else:
		if dialogue_lines.is_empty():
			dialogue_lines = _default_lines_for_role(npc_role)
		line = dialogue_lines[_dialogue_index % dialogue_lines.size()]
		_dialogue_index += 1

	EventBus.popup_dialogue_requested.emit(
		npc_id,
		display_name,
		line,
		global_position + Vector3(0.0, 1.45, 0.0)
	)
	npc_interacted.emit(self, player)


func _handle_merchant_refill(player: PlayerCharacter) -> String:
	var profile: CoopSession.PlayerProfile = player.profile
	var in_safe_spot: bool = (
		profile.current_zone == Terms.ZoneId.MAIN_ZONE
		or profile.current_subzone == Terms.SubzoneId.CARAVAN_CAMP
	)
	var cost_per_charge: int = 4 if in_safe_spot else 8
	var missing: int = maxi(0, profile.max_potion_charges - profile.potion_charges)

	if missing <= 0:
		return "Your Healing Potions are topped off (%d/%d)! Safe travels!" % [profile.potion_charges, profile.max_potion_charges]

	var affordable: int = mini(missing, int(floor(float(profile.gold) / float(cost_per_charge))))
	if affordable <= 0:
		return "Potion refills are %d Gold each here. Gather a few coins and come right back!" % cost_per_charge

	var total_cost: int = affordable * cost_per_charge
	profile.gold -= total_cost
	profile.potion_charges += affordable
	EventBus.sfx_requested.emit("potion", global_position)
	return "Refilled %d Healing Potion(s) for %d Gold (%d/%d ready)!" % [
		affordable,
		total_cost,
		profile.potion_charges,
		profile.max_potion_charges,
	]


func _find_nearest_player() -> Node3D:
	if not is_inside_tree():
		return null
	var best: Node3D = null
	var best_dist: float = 5.5
	for node: Node in get_tree().get_nodes_in_group("players"):
		if not (node is Node3D) or not is_instance_valid(node):
			continue
		var p3d: Node3D = node as Node3D
		var dist: float = global_position.distance_to(p3d.global_position)
		if dist <= best_dist:
			best_dist = dist
			best = p3d
	return best


func _default_lines_for_role(role: String) -> Array[String]:
	match role:
		"guild_steward":
			return [
				"Welcome to the Adventurers' Guild! Press on past Adventurers' Gate to reach Sunlit Meadow.",
				"Briar Overlook lies south past Caravan Camp — defeat the Briar Warden's pack to earn an Ability Roll!",
			]
		"merchant":
			return [
				"Fresh Healing Potions and travel supplies! Safe-haven prices right here!",
			]
		_:
			return [
				"What a lovely morning by the Sunlit Plaza canal!",
				"Mind the Briar Overlook if you're heading out — those Thorn Boars charge fast!",
			]
