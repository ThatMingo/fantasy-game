class_name InteriorManager
extends Node
## Manages all 9 enterable 3D building interiors:
## - Builds interiors via BuildingInteriors
## - Spawns glowing doorway portals at exterior doors, interior exits, & stairs
## - Supports BOTH walk-into threshold (with 1.0s post-teleport cooldown) and
##   Interact button press with floating prompt + HUD interaction chip
## - Performs fast warm screen fade (~0.22s) and moves all active Local Couch
##   Play players together while snapping CouchCameraRig cleanly
## - Exposes interior NPCs, interactables, lights, & Starting Home furniture hook

signal building_entered(building_id: String, label: String)
signal building_exited(building_id: String)
signal door_prompt_changed(prompt_text: String)

const FADE_HALF_DURATION: float = 0.11
const REENTRY_COOLDOWN_SEC: float = 1.0
const WALK_TRIGGER_RADIUS: float = 0.92
const PROMPT_RADIUS: float = 2.65

const DEFAULT_DOOR_DEFS: Array[Dictionary] = [
	{
		"id": "inn",
		"label": "The Hearthstone Inn",
		"door_pos": Vector3(13.5, 2.4, -28.0),
		"exit_pos": Vector3(13.5, 2.4, -26.2),
		"facing": Vector3(0.0, 0.0, 1.0),
	},
	{
		"id": "starting_home",
		"label": "Starting Home",
		"door_pos": Vector3(16.8, 2.4, -28.0),
		"exit_pos": Vector3(16.8, 2.4, -26.2),
		"facing": Vector3(0.0, 0.0, 1.0),
	},
	{
		"id": "merchant_shop",
		"label": "Sunlit Market & Potions Shop",
		"door_pos": Vector3(-12.2, 0.0, 2.2),
		"exit_pos": Vector3(-10.4, 0.0, 2.2),
		"facing": Vector3(1.0, 0.0, 0.0),
	},
	{
		"id": "workshop",
		"label": "Artisan Crafting Workshop",
		"door_pos": Vector3(29.8, 1.4, -8.5),
		"exit_pos": Vector3(29.8, 1.4, -6.7),
		"facing": Vector3(0.0, 0.0, 1.0),
	},
	{
		"id": "stitching_shop",
		"label": "Stitching Shop",
		"door_pos": Vector3(29.8, 1.4, 2.5),
		"exit_pos": Vector3(29.8, 1.4, 4.3),
		"facing": Vector3(0.0, 0.0, 1.0),
	},
	{
		"id": "adventurers_guild",
		"label": "Adventurers' Guildhall",
		"door_pos": Vector3(-8.5, 2.4, -28.2),
		"exit_pos": Vector3(-8.5, 2.4, -26.4),
		"facing": Vector3(0.0, 0.0, 1.0),
	},
	{
		"id": "merchants_guild",
		"label": "Merchants' Guildhall",
		"door_pos": Vector3(2.5, 2.4, -28.2),
		"exit_pos": Vector3(2.5, 2.4, -26.4),
		"facing": Vector3(0.0, 0.0, 1.0),
	},
	{
		"id": "tradesfolk_guild",
		"label": "Tradesfolk Guildhall",
		"door_pos": Vector3(28.5, 1.4, -16.8),
		"exit_pos": Vector3(28.5, 1.4, -15.0),
		"facing": Vector3(0.0, 0.0, 1.0),
	},
	{
		"id": "bank",
		"label": "Royal Bank",
		"door_pos": Vector3(-10.5, 0.0, -18.0),
		"exit_pos": Vector3(-10.5, 0.0, -16.2),
		"facing": Vector3(0.0, 0.0, 1.0),
	},
]


class DoorPortal extends Node3D:
	## Walk-in + Interactable doorway portal node (compatible with PlayerCharacter._find_nearest_interactable).
	var manager: InteriorManager = null
	var portal_id: String = ""
	var action_type: String = "enter" # "enter", "exit", "switch"
	var target_building_id: String = ""
	var display_name: String = ""
	var _prompt_label: Label3D = null
	var _players_in_prompt: int = 0

	func setup_portal(
		p_manager: InteriorManager,
		p_id: String,
		p_action: String,
		p_target_building: String,
		p_label: String,
		p_pos: Vector3,
		p_facing: Vector3 = Vector3(0.0, 0.0, 1.0),
		p_glow_color: Color = Color(1.0, 0.84, 0.44)
	) -> void:
		manager = p_manager
		portal_id = p_id
		action_type = p_action
		target_building_id = p_target_building
		display_name = p_label
		name = "Portal_" + p_id
		position = p_pos
		add_to_group("interactables")

		# Soft glowing threshold ring
		var pad_mat: StandardMaterial3D = MeshFactory.make_emissive_material(p_glow_color, 1.35)
		pad_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pad_mat.albedo_color = Color(p_glow_color.r, p_glow_color.g, p_glow_color.b, 0.65)
		var ring: MeshInstance3D = MeshFactory.make_mesh_instance(
			MeshFactory.create_cylinder(0.62, 0.68, 0.04, 16),
			pad_mat,
			"ThresholdGlow",
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		)
		ring.position = Vector3(0.0, 0.03, 0.0)
		add_child(ring)

		# Walk-into threshold trigger Area3D
		var walk_area: Area3D = Area3D.new()
		walk_area.name = "WalkTrigger"
		walk_area.collision_layer = 0
		walk_area.collision_mask = Terms.LAYER_PLAYER
		walk_area.monitoring = true
		walk_area.monitorable = false
		add_child(walk_area)

		var walk_col: CollisionShape3D = CollisionShape3D.new()
		var walk_shape: CylinderShape3D = CylinderShape3D.new()
		walk_shape.radius = WALK_TRIGGER_RADIUS
		walk_shape.height = 2.0
		walk_col.shape = walk_shape
		walk_col.position = Vector3(0.0, 0.9, 0.0)
		walk_area.add_child(walk_col)
		walk_area.body_entered.connect(_on_walk_body_entered)

		# Prompt proximity Area3D
		var prompt_area: Area3D = Area3D.new()
		prompt_area.name = "PromptTrigger"
		prompt_area.collision_layer = 0
		prompt_area.collision_mask = Terms.LAYER_PLAYER
		prompt_area.monitoring = true
		prompt_area.monitorable = false
		add_child(prompt_area)

		var prompt_col: CollisionShape3D = CollisionShape3D.new()
		var prompt_shape: SphereShape3D = SphereShape3D.new()
		prompt_shape.radius = PROMPT_RADIUS
		prompt_col.shape = prompt_shape
		prompt_col.position = Vector3(0.0, 0.8, 0.0)
		prompt_area.add_child(prompt_col)
		prompt_area.body_entered.connect(_on_prompt_body_entered)
		prompt_area.body_exited.connect(_on_prompt_body_exited)

		# Floating 3D prompt label (visible when near)
		_prompt_label = Label3D.new()
		_prompt_label.name = "PromptLabel"
		_prompt_label.text = display_name
		_prompt_label.position = Vector3(0.0, 1.85, 0.0) + p_facing.normalized() * 0.15
		_prompt_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_prompt_label.font_size = 26
		_prompt_label.pixel_size = 0.011
		_prompt_label.modulate = Color(1.0, 0.93, 0.72)
		_prompt_label.outline_modulate = Color(0.14, 0.09, 0.06, 0.96)
		_prompt_label.outline_size = 6
		_prompt_label.visible = false
		add_child(_prompt_label)

	func interact(player: PlayerCharacter) -> void:
		if manager == null or player == null:
			return
		_trigger()

	func _on_walk_body_entered(body: Node3D) -> void:
		if not (body is PlayerCharacter):
			return
		_trigger()

	func _on_prompt_body_entered(body: Node3D) -> void:
		if not (body is PlayerCharacter):
			return
		_players_in_prompt += 1
		if _prompt_label != null:
			_prompt_label.visible = true
		if manager != null:
			manager._show_portal_prompt(display_name)

	func _on_prompt_body_exited(body: Node3D) -> void:
		if not (body is PlayerCharacter):
			return
		_players_in_prompt = maxi(0, _players_in_prompt - 1)
		if _players_in_prompt == 0:
			if _prompt_label != null:
				_prompt_label.visible = false
			if manager != null:
				manager._clear_portal_prompt(display_name)

	func _trigger() -> void:
		if manager == null:
			return
		manager._on_portal_triggered(self)


var _world_root: Node3D = null
var _camera_rig: CouchCameraRig = null
var _interactables_parent: Node3D = null
var _players_getter: Callable = Callable()
var _zone_manager: ZoneManager = null

var _interiors_data: Dictionary = {}
var _buildings: Dictionary = {}
var _door_defs: Dictionary = {} # building_id -> Dictionary
var _portals_root: Node3D = null
var _current_building_id: String = ""
var _last_exterior_building_id: String = ""
var _is_transitioning: bool = false
var _cooldown_timer: float = 0.0

var _fade_layer: CanvasLayer = null
var _fade_rect: ColorRect = null
var _active_prompt_text: String = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	if _cooldown_timer > 0.0:
		_cooldown_timer = maxf(0.0, _cooldown_timer - delta)


func setup(
	world_root: Node3D,
	building_doors: Array[Dictionary],
	players_getter: Callable,
	camera_rig: CouchCameraRig,
	interactables_parent: Node3D
) -> void:
	_clear_previous_setup()
	_world_root = world_root
	_players_getter = players_getter
	_camera_rig = camera_rig
	_interactables_parent = interactables_parent

	if _world_root != null:
		_zone_manager = _world_root.get_node_or_null("ZoneManager") as ZoneManager

	_interiors_data = BuildingInteriors.build_all(_world_root)
	_buildings = _interiors_data.get("buildings", {}) as Dictionary

	_index_door_defs(building_doors)
	_register_zone_manager_regions()
	_spawn_all_portals()
	_ensure_fade_overlay()


func _clear_previous_setup() -> void:
	if _portals_root != null and is_instance_valid(_portals_root):
		_portals_root.queue_free()
		_portals_root = null
	var old_interiors: Node = _interiors_data.get("root", null) as Node
	if old_interiors != null and is_instance_valid(old_interiors):
		old_interiors.queue_free()
	_interiors_data.clear()
	_buildings.clear()
	_door_defs.clear()
	_current_building_id = ""
	_last_exterior_building_id = ""
	_cooldown_timer = 0.0
	_is_transitioning = false


func _index_door_defs(building_doors: Array[Dictionary]) -> void:
	for default_def: Dictionary in DEFAULT_DOOR_DEFS:
		var bid: String = str(default_def.get("id", ""))
		if not bid.is_empty():
			_door_defs[bid] = default_def.duplicate(true)

	for door_def: Dictionary in building_doors:
		var bid: String = str(door_def.get("id", ""))
		if bid.is_empty():
			continue
		var merged: Dictionary = (_door_defs.get(bid, {}) as Dictionary).duplicate(true)
		for key: Variant in door_def.keys():
			merged[key] = door_def[key]
		if not merged.has("label") or str(merged.get("label", "")).is_empty():
			merged["label"] = BuildingInteriors.BUILDING_LABELS.get(bid, bid.capitalize())
		_door_defs[bid] = merged


func _register_zone_manager_regions() -> void:
	if _zone_manager == null and _world_root != null:
		_zone_manager = _world_root.get_node_or_null("ZoneManager") as ZoneManager
	if _zone_manager == null:
		return

	var raw_regions: Array = _interiors_data.get("interior_regions", []) as Array
	var enriched: Array[Dictionary] = []
	for reg_v: Variant in raw_regions:
		if not (reg_v is Dictionary):
			continue
		var reg: Dictionary = (reg_v as Dictionary).duplicate(true)
		var bid: String = str(reg.get("building_id", ""))
		var door_info: Dictionary = _door_defs.get(bid, {}) as Dictionary
		reg["building_label"] = get_building_label(bid)
		if door_info.has("exit_pos"):
			reg["exterior_pos"] = door_info["exit_pos"]
		elif door_info.has("door_pos"):
			reg["exterior_pos"] = door_info["door_pos"]
		enriched.append(reg)
	_zone_manager.clear_interior_regions()
	_zone_manager.register_interior_regions(enriched)


func _spawn_all_portals() -> void:
	var parent_node: Node3D = _interactables_parent if _interactables_parent != null else _world_root
	if parent_node == null:
		return

	_portals_root = Node3D.new()
	_portals_root.name = "InteriorDoorPortals"
	parent_node.add_child(_portals_root)

	# 1. Exterior building doorway portals
	for bid: String in get_building_ids():
		var door_info: Dictionary = _door_defs.get(bid, {}) as Dictionary
		if door_info.is_empty():
			continue
		var door_pos: Vector3 = door_info.get("door_pos", Vector3.ZERO) as Vector3
		var facing: Vector3 = door_info.get("facing", Vector3(0.0, 0.0, 1.0)) as Vector3
		var label: String = get_building_label(bid)
		var portal: DoorPortal = DoorPortal.new()
		_portals_root.add_child(portal)
		portal.setup_portal(
			self,
			"ext_%s" % bid,
			"enter",
			bid,
			"Enter: %s" % label,
			door_pos,
			facing,
			Color(1.0, 0.84, 0.44)
		)

	# 2. Interior exit & connecting stair portals
	for bid: String in _buildings.keys():
		var b_data: Dictionary = _buildings[bid] as Dictionary
		var exit_pos: Vector3 = b_data.get("exit_door_pos", Vector3.ZERO) as Vector3
		var exit_portal: DoorPortal = DoorPortal.new()
		_portals_root.add_child(exit_portal)
		exit_portal.setup_portal(
			self,
			"int_exit_%s" % bid,
			"exit",
			"",
			"Exit to Main Zone",
			exit_pos,
			Vector3(0.0, 0.0, -1.0),
			Color(0.68, 0.94, 0.72)
		)

		var stairs_list: Array = b_data.get("stairs_portals", []) as Array
		for s_v: Variant in stairs_list:
			if not (s_v is Dictionary):
				continue
			var s_dict: Dictionary = s_v as Dictionary
			var sp: DoorPortal = DoorPortal.new()
			_portals_root.add_child(sp)
			sp.setup_portal(
				self,
				str(s_dict.get("id", "stairs_%s" % bid)),
				"switch",
				str(s_dict.get("target_building", "")),
				str(s_dict.get("label", "Stairs")),
				s_dict.get("position", Vector3.ZERO) as Vector3,
				Vector3(0.0, 0.0, 1.0),
				Color(0.96, 0.80, 0.48)
			)


func _ensure_fade_overlay() -> void:
	if _fade_layer != null and is_instance_valid(_fade_layer):
		return
	var host: Node = get_parent() if get_parent() != null else _world_root
	if host == null:
		return

	_fade_layer = CanvasLayer.new()
	_fade_layer.name = "InteriorTransitionFade"
	_fade_layer.layer = 35
	_fade_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	_fade_layer.visible = false
	host.add_child(_fade_layer)

	_fade_rect = ColorRect.new()
	_fade_rect.name = "FadeRect"
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.color = Color(0.07, 0.05, 0.03, 0.0)
	_fade_layer.add_child(_fade_rect)


# ---------------------------------------------------------------------------
# Public API (main.gd, DebugMenuUI, and doorway triggers)
# ---------------------------------------------------------------------------

func get_building_ids() -> Array[String]:
	var ids: Array[String] = []
	for bid: String in BuildingInteriors.BUILDING_ORDER:
		if _buildings.has(bid):
			ids.append(bid)
	return ids


func get_building_label(building_id: String) -> String:
	if _door_defs.has(building_id):
		var lbl: String = str((_door_defs[building_id] as Dictionary).get("label", ""))
		if not lbl.is_empty():
			return lbl
	if _buildings.has(building_id):
		return str((_buildings[building_id] as Dictionary).get("label", building_id))
	return str(BuildingInteriors.BUILDING_LABELS.get(building_id, building_id))


func get_current_building_id() -> String:
	return _current_building_id


func get_current_building_label() -> String:
	if _current_building_id.is_empty():
		return ""
	return get_building_label(_current_building_id)


func get_current_location_display() -> String:
	if _current_building_id.is_empty():
		return ""
	return "%s · %s" % [Terms.zone_name(Terms.ZoneId.MAIN_ZONE), get_current_building_label()]


func get_interior_interactable_spawns() -> Array[Dictionary]:
	var raw: Array = _interiors_data.get("interactable_spawns", []) as Array
	var out: Array[Dictionary] = []
	for item: Variant in raw:
		if item is Dictionary:
			out.append((item as Dictionary).duplicate(true))
	return out


func get_interior_npc_spawns() -> Array[Dictionary]:
	var raw: Array = _interiors_data.get("npc_spawns", []) as Array
	var out: Array[Dictionary] = []
	for item: Variant in raw:
		if item is Dictionary:
			out.append((item as Dictionary).duplicate(true))
	return out


func get_interior_lights() -> Dictionary:
	return {
		"lantern_lights": _interiors_data.get("lantern_lights", []),
		"campfire_lights": _interiors_data.get("campfire_lights", []),
		"emissive_materials": _interiors_data.get("emissive_materials", []),
	}


func get_interior_regions() -> Array[Dictionary]:
	var raw: Array = _interiors_data.get("interior_regions", []) as Array
	var out: Array[Dictionary] = []
	for r: Variant in raw:
		if r is Dictionary:
			out.append((r as Dictionary).duplicate(true))
	return out


func get_building_entry_position(building_id: String) -> Vector3:
	if _buildings.has(building_id):
		return (_buildings[building_id] as Dictionary).get("entry_pos", Vector3.ZERO) as Vector3
	return Vector3.ZERO


func get_building_exit_position(building_id: String) -> Vector3:
	if _door_defs.has(building_id):
		var d: Dictionary = _door_defs[building_id] as Dictionary
		if d.has("exit_pos"):
			return d["exit_pos"] as Vector3
		if d.has("door_pos"):
			return (d["door_pos"] as Vector3) + Vector3(0.0, 0.0, 1.8)
	return Vector3(0.0, 0.2, 0.0)


func enter_building(building_id: String, instant: bool = false) -> bool:
	if not _buildings.has(building_id):
		push_warning("InteriorManager: Unknown building_id '%s'" % building_id)
		return false
	if _is_transitioning:
		return false

	# Remember exterior doorstep from Main Zone (don't overwrite with starting_home when walking upstairs from inn)
	if _current_building_id.is_empty():
		_last_exterior_building_id = building_id
	elif building_id != "starting_home" and building_id != "inn":
		_last_exterior_building_id = building_id

	var target_pos: Vector3 = get_building_entry_position(building_id)
	var use_fade: bool = (not instant) and is_inside_tree() and _fade_rect != null

	if not use_fade:
		_apply_enter_building(building_id, target_pos)
		return true

	_transition_with_fade(func() -> void:
		_apply_enter_building(building_id, target_pos)
	)
	return true


func exit_current_building(instant: bool = false) -> bool:
	if _current_building_id.is_empty():
		return false
	if _is_transitioning:
		return false

	var exited_id: String = _current_building_id
	var return_building_id: String = exited_id
	if not _last_exterior_building_id.is_empty() and (exited_id == "starting_home" or exited_id == "inn"):
		return_building_id = exited_id
	if not _door_defs.has(return_building_id):
		return_building_id = _last_exterior_building_id if _door_defs.has(_last_exterior_building_id) else "inn"

	var exit_pos: Vector3 = get_building_exit_position(return_building_id)
	var use_fade: bool = (not instant) and is_inside_tree() and _fade_rect != null

	if not use_fade:
		_apply_exit_building(exited_id, exit_pos)
		return true

	_transition_with_fade(func() -> void:
		_apply_exit_building(exited_id, exit_pos)
	)
	return true


func render_placed_furniture(placed_items: Array, customization: Dictionary = {}) -> void:
	if not _buildings.has("starting_home"):
		return
	BuildingInteriors.render_placed_furniture(
		_buildings["starting_home"] as Dictionary,
		placed_items,
		customization
	)


func sync_starting_home(housing_system: HousingSystem, owner_profile: RefCounted = null) -> void:
	if housing_system == null:
		return
	var prof: RefCounted = owner_profile
	if prof == null:
		var coop: Node = _get_autoload("CoopSession")
		if coop != null:
			prof = coop.call("get_player", 0) as RefCounted
	if prof == null:
		return
	var home_inst: Dictionary = housing_system.get_home_instance(prof, HousingSystem.STARTING_HOME_ID)
	if home_inst.is_empty():
		return
	render_placed_furniture(
		home_inst.get("placed_items", []) as Array,
		{
			"wall_style": str(home_inst.get("wall_style", "")),
			"floor_style": str(home_inst.get("floor_style", "")),
			"lighting_style": str(home_inst.get("lighting_style", "")),
		}
	)


# ---------------------------------------------------------------------------
# Internal Teleportation & Fade
# ---------------------------------------------------------------------------

func _on_portal_triggered(portal: DoorPortal) -> void:
	if _is_transitioning or _cooldown_timer > 0.0:
		return
	match portal.action_type:
		"enter":
			enter_building(portal.target_building_id, false)
		"switch":
			enter_building(portal.target_building_id, false)
		"exit":
			exit_current_building(false)


func _transition_with_fade(midpoint_fn: Callable) -> void:
	_is_transitioning = true
	@warning_ignore("missing_await")
	_fade_transition_async(midpoint_fn)


func _fade_transition_async(midpoint_fn: Callable) -> void:
	if _fade_layer != null:
		_fade_layer.visible = true
	if _fade_rect != null:
		var tw_in: Tween = create_tween()
		tw_in.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw_in.tween_property(_fade_rect, "color:a", 1.0, FADE_HALF_DURATION)
		await tw_in.finished

	midpoint_fn.call()
	_cooldown_timer = REENTRY_COOLDOWN_SEC

	if _fade_rect != null:
		var tw_out: Tween = create_tween()
		tw_out.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw_out.tween_property(_fade_rect, "color:a", 0.0, FADE_HALF_DURATION)
		await tw_out.finished

	if _fade_layer != null:
		_fade_layer.visible = false
	_is_transitioning = false


func _apply_enter_building(building_id: String, target_pos: Vector3) -> void:
	_current_building_id = building_id
	_cooldown_timer = REENTRY_COOLDOWN_SEC
	_clear_portal_prompt(_active_prompt_text)
	_move_all_players_to(target_pos, Vector3(0.0, 0.0, -1.0))
	var label: String = get_building_label(building_id)
	building_entered.emit(building_id, label)
	var bus: Node = _get_autoload("EventBus")
	if bus != null:
		bus.emit_signal("sfx_requested", "door_enter", target_pos)


func _apply_exit_building(exited_id: String, exit_pos: Vector3) -> void:
	_current_building_id = ""
	_cooldown_timer = REENTRY_COOLDOWN_SEC
	_clear_portal_prompt(_active_prompt_text)
	_move_all_players_to(exit_pos, Vector3(0.0, 0.0, 1.0))
	building_exited.emit(exited_id)
	var bus: Node = _get_autoload("EventBus")
	if bus != null:
		bus.emit_signal("sfx_requested", "door_exit", exit_pos)


func _move_all_players_to(base_pos: Vector3, facing_hint: Vector3) -> void:
	var players: Array = _resolve_active_players()
	var offsets: Array[Vector3] = [
		Vector3(0.0, 0.12, 0.0),
		Vector3(-0.95, 0.12, -0.35),
		Vector3(0.95, 0.12, -0.35),
		Vector3(0.0, 0.12, -0.85),
	]
	if players.size() == 2:
		offsets = [
			Vector3(-0.65, 0.12, 0.0),
			Vector3(0.65, 0.12, 0.0),
		]

	for i: int in range(players.size()):
		var p: PlayerCharacter = players[i] as PlayerCharacter
		if p == null or not is_instance_valid(p):
			continue
		var off: Vector3 = offsets[i % offsets.size()]
		p.velocity = Vector3.ZERO
		p.global_position = base_pos + off
		if p.has_method("set_facing_dir") and facing_hint.length_squared() > 0.01:
			p.call("set_facing_dir", facing_hint.normalized())
		elif facing_hint.length_squared() > 0.01:
			p.set("_facing_dir", facing_hint.normalized())
			if p.has_method("_sync_visual_facing"):
				p.call("_sync_visual_facing")
		if _zone_manager != null:
			_zone_manager.update_player_location(p.player_id, p.global_position)

	if _camera_rig != null and is_instance_valid(_camera_rig):
		_camera_rig.snap_to_targets()


func _resolve_active_players() -> Array:
	if _players_getter.is_valid():
		var res: Variant = _players_getter.call()
		if res is Array:
			return res as Array
	if is_inside_tree():
		return get_tree().get_nodes_in_group("players")
	return []


func _show_portal_prompt(prompt_text: String) -> void:
	_active_prompt_text = prompt_text
	door_prompt_changed.emit(prompt_text)
	var hud: Node = _find_game_hud()
	if hud != null and hud.has_method("show_interaction_prompt"):
		hud.call("show_interaction_prompt", prompt_text)


func _clear_portal_prompt(prompt_text: String) -> void:
	if _active_prompt_text == prompt_text or prompt_text.is_empty():
		_active_prompt_text = ""
		door_prompt_changed.emit("")
		var hud: Node = _find_game_hud()
		if hud != null and hud.has_method("hide_interaction_prompt"):
			hud.call("hide_interaction_prompt")


func _find_game_hud() -> Node:
	if not is_inside_tree():
		return null
	var scene: Node = get_tree().current_scene
	if scene != null:
		var hud: Node = scene.get_node_or_null("GameHUD")
		if hud != null:
			return hud
	if _world_root != null and _world_root.get_parent() != null:
		return _world_root.get_parent().get_node_or_null("GameHUD")
	return null


func _get_autoload(node_name: String) -> Node:
	if is_inside_tree():
		return get_tree().root.get_node_or_null(node_name)
	var ml: MainLoop = Engine.get_main_loop()
	if ml is SceneTree:
		return (ml as SceneTree).root.get_node_or_null(node_name)
	return null
