class_name ZoneManager
extends Node
## Tracks each player's Zone/Subzone presence, personal discoveries (Zones,
## Subzones, Fast Travel Points, and hidden Secrets), Training Grounds / PvP
## Arena state, Zone leave/return respawn triggers, and DayNightCycle blending.

signal secret_discovered(player_id: int, secret_id: String, secret_data: Dictionary)
signal zone_reentered(zone_id: Terms.ZoneId)
signal interior_location_changed(player_id: int, building_id: String, building_label: String)

const INTERIOR_X_THRESHOLD: float = 160.0

var day_night_cycle: DayNightCycle = null
var subzone_regions: Array[Dictionary] = []
var interior_regions: Array[Dictionary] = []
var secret_markers: Array[Dictionary] = []

# player_id (int) -> Vector3
var player_positions: Dictionary = {}
var player_interior_buildings: Dictionary = {} # player_id (int) -> building_id (String)
var player_interior_labels: Dictionary = {} # player_id (int) -> building_label (String)

# Tracks whether any player is currently visiting a wild Zone, and whether the
# entire party left since the previous visit (for leave/return enemy respawning).
var _zone_currently_occupied: Dictionary = {} # int(ZoneId) -> bool
var _zone_was_visited_then_left: Dictionary = {} # int(ZoneId) -> bool


func _ready() -> void:
	_ensure_default_fast_travel_coordinates()


func _ensure_default_fast_travel_coordinates() -> void:
	var ws: Node = _get_autoload("WorldState")
	if ws != null:
		ws.call(
			"register_fast_travel_point",
			"riverside_camp",
			"Riverside Camp",
			Terms.ZoneId.SUNLIT_MEADOW,
			Terms.SubzoneId.RIVERSIDE_CAMP,
			Vector3(-16.0, 0.0, 96.0),
			2
		)


func bind_day_night_cycle(cycle: DayNightCycle) -> void:
	day_night_cycle = cycle
	if day_night_cycle != null:
		day_night_cycle.set_target_zone_mood(compute_zone_mood_blend())


func register_subzone_regions(regions: Array[Dictionary]) -> void:
	for region: Dictionary in regions:
		subzone_regions.append(region.duplicate(true))


func clear_subzone_regions() -> void:
	subzone_regions.clear()


func register_interior_regions(regions: Array[Dictionary]) -> void:
	for region: Dictionary in regions:
		interior_regions.append(region.duplicate(true))


func clear_interior_regions() -> void:
	interior_regions.clear()


func register_secret_markers(markers: Array[Dictionary]) -> void:
	for marker: Dictionary in markers:
		var m_id: String = str(marker.get("id", ""))
		var replaced: bool = false
		for i: int in range(secret_markers.size()):
			if str(secret_markers[i].get("id", "")) == m_id:
				secret_markers[i] = marker.duplicate(true)
				replaced = true
				break
		if not replaced:
			secret_markers.append(marker.duplicate(true))


func clear_secret_markers() -> void:
	secret_markers.clear()


func resolve_location(world_pos: Vector3) -> Dictionary:
	# Isolated building interior pockets live at X >= INTERIOR_X_THRESHOLD and
	# always resolve cleanly as safe MAIN_ZONE interiors (never Sunlit Meadow).
	if world_pos.x >= INTERIOR_X_THRESHOLD:
		var interior_subzone: Terms.SubzoneId = Terms.SubzoneId.SUNLIT_PLAZA
		var interior_building_id: String = ""
		var interior_building_label: String = ""
		var has_exterior: bool = false
		var exterior_pos: Vector3 = Vector3.ZERO
		for region: Dictionary in interior_regions:
			var min_p: Vector3 = region.get("min_pos", Vector3.ZERO) as Vector3
			var max_p: Vector3 = region.get("max_pos", Vector3.ZERO) as Vector3
			if (
				world_pos.x >= min_p.x and world_pos.x <= max_p.x
				and world_pos.y >= min_p.y and world_pos.y <= max_p.y
				and world_pos.z >= min_p.z and world_pos.z <= max_p.z
			):
				interior_subzone = int(region.get("subzone_id", int(Terms.SubzoneId.SUNLIT_PLAZA))) as Terms.SubzoneId
				interior_building_id = str(region.get("building_id", ""))
				interior_building_label = str(region.get("building_label", ""))
				if region.has("exterior_pos"):
					has_exterior = true
					exterior_pos = region.get("exterior_pos", Vector3.ZERO) as Vector3
				break
		var result: Dictionary = {
			"zone_id": Terms.ZoneId.MAIN_ZONE,
			"subzone_id": interior_subzone,
			"is_interior": true,
			"building_id": interior_building_id,
			"building_label": interior_building_label,
		}
		if has_exterior:
			result["exterior_pos"] = exterior_pos
		return result

	# Main Zone occupies Z < 20.0; Sunlit Meadow occupies Z >= 20.0.
	var zone_id: Terms.ZoneId = Terms.ZoneId.MAIN_ZONE if world_pos.z < 20.0 else Terms.ZoneId.SUNLIT_MEADOW

	# Check registered subzone_regions first (prefer more specific subzones over larger plaza wrappers)
	var matched_subzone: Terms.SubzoneId = Terms.SubzoneId.NONE
	var best_volume: float = INF
	for region: Dictionary in subzone_regions:
		var r_zone: Terms.ZoneId = int(region.get("zone_id", int(zone_id))) as Terms.ZoneId
		if r_zone != zone_id:
			continue
		var min_p: Vector3 = region.get("min_pos", Vector3.ZERO) as Vector3
		var max_p: Vector3 = region.get("max_pos", Vector3.ZERO) as Vector3
		if (
			world_pos.x >= min_p.x and world_pos.x <= max_p.x
			and world_pos.y >= min_p.y and world_pos.y <= max_p.y
			and world_pos.z >= min_p.z and world_pos.z <= max_p.z
		):
			var ext: Vector3 = max_p - min_p
			var vol: float = maxf(0.01, ext.x * ext.y * ext.z)
			if vol < best_volume:
				best_volume = vol
				matched_subzone = int(region.get("subzone_id", int(Terms.SubzoneId.NONE))) as Terms.SubzoneId

	if matched_subzone != Terms.SubzoneId.NONE:
		return {
			"zone_id": zone_id,
			"subzone_id": matched_subzone,
		}

	# Coordinate fallbacks when subzone_regions are not registered or position is outside subzone boxes
	if zone_id == Terms.ZoneId.MAIN_ZONE:
		var subzone: Terms.SubzoneId = Terms.SubzoneId.SUNLIT_PLAZA
		if world_pos.x >= -46.0 and world_pos.x <= -32.5 and world_pos.z >= -34.0 and world_pos.z <= 10.0:
			subzone = Terms.SubzoneId.PVP_ARENA
		elif world_pos.x >= -32.5 and world_pos.x < -16.0 and world_pos.z >= -20.0 and world_pos.z <= 2.0:
			subzone = Terms.SubzoneId.TRAINING_GROUNDS
		elif world_pos.z < -20.0 and world_pos.x >= -20.0 and world_pos.x <= 26.0:
			subzone = Terms.SubzoneId.GUILDHALL_QUARTER
		elif world_pos.x >= 10.0 and world_pos.z >= -22.0 and world_pos.z <= 14.0:
			subzone = Terms.SubzoneId.CANAL_TERRACE
		elif world_pos.z >= 10.0 and world_pos.x >= -10.0 and world_pos.x < 10.0:
			subzone = Terms.SubzoneId.ADVENTURERS_GATE
		return {
			"zone_id": Terms.ZoneId.MAIN_ZONE,
			"subzone_id": subzone,
		}

	var meadow_subzone: Terms.SubzoneId = Terms.SubzoneId.NONE
	if world_pos.x >= -10.0 and world_pos.x <= 10.0 and world_pos.z >= 35.0 and world_pos.z <= 49.0:
		meadow_subzone = Terms.SubzoneId.CARAVAN_CAMP
	elif world_pos.x >= 16.0 and world_pos.x <= 40.0 and world_pos.z >= 45.0 and world_pos.z <= 68.0:
		meadow_subzone = Terms.SubzoneId.WHISPERING_ORCHARD
	elif world_pos.x >= -38.0 and world_pos.x <= -14.0 and world_pos.z >= 54.0 and world_pos.z <= 74.0:
		meadow_subzone = Terms.SubzoneId.COLLAPSED_STATUE
	elif world_pos.x >= 19.0 and world_pos.x <= 46.0 and world_pos.z >= 71.0 and world_pos.z <= 95.0:
		meadow_subzone = Terms.SubzoneId.MOSSY_HOLLOW_CAVE
	elif world_pos.x >= -32.0 and world_pos.x <= -14.8 and world_pos.z >= 86.0 and world_pos.z <= 108.0:
		meadow_subzone = Terms.SubzoneId.RIVERSIDE_CAMP
	elif world_pos.x >= -14.5 and world_pos.x <= 14.5 and world_pos.z >= 79.0 and world_pos.z <= 126.0:
		meadow_subzone = Terms.SubzoneId.BRIAR_OVERLOOK

	return {
		"zone_id": Terms.ZoneId.SUNLIT_MEADOW,
		"subzone_id": meadow_subzone,
	}


func _get_autoload(node_name: String) -> Node:
	var ml: MainLoop = Engine.get_main_loop()
	if ml is SceneTree:
		return (ml as SceneTree).root.get_node_or_null(node_name)
	return null


func update_player_location(player_id: int, world_pos: Vector3) -> Dictionary:
	var resolved: Dictionary = resolve_location(world_pos)
	var zone_id: Terms.ZoneId = resolved["zone_id"] as Terms.ZoneId
	var subzone_id: Terms.SubzoneId = resolved["subzone_id"] as Terms.SubzoneId

	var is_interior: bool = bool(resolved.get("is_interior", false))
	var building_id: String = str(resolved.get("building_id", "")) if is_interior else ""
	var building_label: String = str(resolved.get("building_label", "")) if is_interior else ""
	var prev_building: String = str(player_interior_buildings.get(player_id, ""))
	if is_interior:
		player_interior_buildings[player_id] = building_id
		player_interior_labels[player_id] = building_label
	else:
		player_interior_buildings.erase(player_id)
		player_interior_labels.erase(player_id)

	var map_pos: Vector3 = world_pos
	if is_interior and resolved.has("exterior_pos"):
		map_pos = resolved["exterior_pos"] as Vector3
	player_positions[player_id] = map_pos

	var coop: Node = _get_autoload("CoopSession")
	var bus: Node = _get_autoload("EventBus")
	var ws: Node = _get_autoload("WorldState")
	var profile: RefCounted = (coop.call("get_player", player_id) as RefCounted) if coop != null else null
	if profile != null:
		profile.set_meta("interior_building_id", building_id)
		profile.set_meta("interior_label", building_label)
		var discovered_zones: Array = profile.get("discovered_zones") as Array
		var discovered_subzones: Array = profile.get("discovered_subzones") as Array
		var display_name: String = str(profile.get("display_name"))

		var is_new_zone: bool = not (zone_id in discovered_zones)
		var is_new_subzone: bool = (subzone_id != Terms.SubzoneId.NONE) and not (subzone_id in discovered_subzones)

		coop.call("set_player_zone", player_id, zone_id, subzone_id)

		# Fast Travel Point unlocks on first personal entry
		var ft_unlock_id: String = _fast_travel_id_for_subzone(subzone_id)
		if not ft_unlock_id.is_empty():
			coop.call("record_personal_discovery", player_id, zone_id, subzone_id, ft_unlock_id)

		# PvP Arena & Training Grounds per-player tracking
		if ws != null:
			var in_pvp: bool = bool(ws.call("is_in_pvp_arena", world_pos))
			var prev_pvp: bool = bool(profile.get("is_in_pvp_arena"))
			if in_pvp != prev_pvp:
				profile.set("is_in_pvp_arena", in_pvp)
				if bus != null:
					bus.emit_signal("pvp_zone_changed", player_id, in_pvp)

			var in_training: bool = bool(ws.call("is_in_training_grounds", world_pos))
			var prev_training: bool = bool(profile.get("is_in_training_grounds"))
			if in_training != prev_training:
				profile.set("is_in_training_grounds", in_training)
				if prev_training and not in_training and not bool(profile.get("is_downed")):
					# Health is fully restored after Training Grounds per design/gameplay-spec.md
					profile.set("hp", float(profile.call("get_effective_max_hp")))

		if bus != null:
			if is_new_zone:
				var sub_title: String = Terms.subzone_name(subzone_id)
				var subtitle: String = sub_title if not sub_title.is_empty() else "A new region awaits exploration."
				bus.emit_signal(
					"notification_banner",
					"Discovered: " + Terms.zone_name(zone_id),
					display_name + " — " + subtitle,
					Color(0.56, 0.88, 0.58)
				)
			elif is_new_subzone:
				bus.emit_signal(
					"notification_banner",
					"Discovered: " + Terms.subzone_name(subzone_id),
					display_name + " — " + Terms.zone_name(zone_id),
					Color(0.95, 0.80, 0.42)
				)

		# Personal hidden secret discovery check
		check_secret_discoveries(player_id, world_pos)

	_update_zone_occupancy_and_respawns()

	if prev_building != building_id:
		interior_location_changed.emit(player_id, building_id, building_label)

	if day_night_cycle != null:
		day_night_cycle.set_target_zone_mood(compute_zone_mood_blend())

	return resolved


func get_player_interior_id(player_id: int) -> String:
	return str(player_interior_buildings.get(player_id, ""))


func get_player_interior_label(player_id: int) -> String:
	return str(player_interior_labels.get(player_id, ""))


func get_player_location_display(player_id: int) -> String:
	var b_label: String = get_player_interior_label(player_id)
	if not b_label.is_empty():
		return "%s · %s" % [Terms.zone_name(Terms.ZoneId.MAIN_ZONE), b_label]
	var coop: Node = _get_autoload("CoopSession")
	var profile: RefCounted = (coop.call("get_player", player_id) as RefCounted) if coop != null else null
	if profile != null:
		var z_str: String = Terms.zone_name(int(profile.get("current_zone")) as Terms.ZoneId)
		var sz_str: String = Terms.subzone_name(int(profile.get("current_subzone")) as Terms.SubzoneId)
		return "%s · %s" % [z_str, sz_str] if not sz_str.is_empty() else z_str
	return Terms.zone_name(Terms.ZoneId.MAIN_ZONE)


func _fast_travel_id_for_subzone(subzone_id: Terms.SubzoneId) -> String:
	match subzone_id:
		Terms.SubzoneId.ADVENTURERS_GATE:
			return "main_zone_gate"
		Terms.SubzoneId.CARAVAN_CAMP:
			return "meadow_caravan_camp"
		Terms.SubzoneId.RIVERSIDE_CAMP:
			return "riverside_camp"
	return ""


func check_secret_discoveries(player_id: int, world_pos: Vector3) -> Array[String]:
	var newly_found: Array[String] = []
	for marker: Dictionary in secret_markers:
		var m_pos: Vector3 = marker.get("position", Vector3.ZERO) as Vector3
		var radius: float = float(marker.get("radius", 3.5))
		var flat_dist: float = Vector2(world_pos.x - m_pos.x, world_pos.z - m_pos.z).length()
		if flat_dist <= radius:
			var sec_id: String = str(marker.get("id", ""))
			if discover_secret(player_id, sec_id, marker):
				newly_found.append(sec_id)
	return newly_found


func discover_secret(player_id: int, secret_id: String, secret_data: Dictionary = {}) -> bool:
	if secret_id.is_empty():
		return false
	var coop: Node = _get_autoload("CoopSession")
	var bus: Node = _get_autoload("EventBus")
	var profile: RefCounted = (coop.call("get_player", player_id) as RefCounted) if coop != null else null
	if profile == null:
		return false

	var secrets: Array = profile.get("discovered_secrets") as Array
	if secret_id in secrets:
		return false

	secrets.append(secret_id)
	var data: Dictionary = secret_data
	if data.is_empty():
		for marker: Dictionary in secret_markers:
			if str(marker.get("id", "")) == secret_id:
				data = marker
				break

	var reward: Dictionary = data.get("reward", {}) as Dictionary
	var recipe_id: String = str(reward.get("recipe_id", ""))
	if not recipe_id.is_empty():
		var recipes: Array = profile.get("learned_recipes") as Array
		if not (recipe_id in recipes):
			recipes.append(recipe_id)

	var sec_name: String = str(data.get("name", secret_id))
	if bus != null:
		bus.emit_signal(
			"notification_banner",
			"Secret Discovered: " + sec_name,
			str(profile.get("display_name")) + " uncovered a hidden secret!",
			Color(0.76, 0.62, 0.98)
		)
	secret_discovered.emit(player_id, secret_id, data.duplicate(true))
	return true


func _update_zone_occupancy_and_respawns() -> void:
	var ws: Node = _get_autoload("WorldState")
	if ws == null:
		return

	var meadow_key: int = int(Terms.ZoneId.SUNLIT_MEADOW)
	var anyone_in_meadow: bool = false
	for pid: Variant in player_positions.keys():
		var pos: Vector3 = player_positions[pid] as Vector3
		if pos.x < INTERIOR_X_THRESHOLD and pos.z >= 20.0:
			anyone_in_meadow = true
			break

	var was_occupied: bool = bool(_zone_currently_occupied.get(meadow_key, false))
	var was_left: bool = bool(_zone_was_visited_then_left.get(meadow_key, false))

	if anyone_in_meadow:
		if not was_occupied and was_left:
			_zone_was_visited_then_left[meadow_key] = false
			ws.call("on_zone_left_and_reentered", Terms.ZoneId.SUNLIT_MEADOW)
			zone_reentered.emit(Terms.ZoneId.SUNLIT_MEADOW)
		_zone_currently_occupied[meadow_key] = true
	else:
		if was_occupied:
			_zone_currently_occupied[meadow_key] = false
			_zone_was_visited_then_left[meadow_key] = true


func fast_travel_to(player_id: int, point_id: String, move_whole_party: bool = false) -> Dictionary:
	var coop: Node = _get_autoload("CoopSession")
	var ws: Node = _get_autoload("WorldState")
	if coop == null or ws == null:
		return {"success": false, "reason": "missing_autoload"}

	var profile: RefCounted = coop.call("get_player", player_id) as RefCounted
	if profile == null:
		return {"success": false, "reason": "invalid_player"}

	var unlocked: Array = profile.get("discovered_fast_travel") as Array
	if not (point_id in unlocked):
		return {"success": false, "reason": "not_discovered"}

	var pt: RefCounted = ws.call("get_fast_travel_point", point_id) as RefCounted
	if pt == null:
		return {"success": false, "reason": "unknown_point"}

	var target_pos: Vector3 = pt.get("position") as Vector3
	if move_whole_party:
		var all_players: Array = coop.call("get_all_players") as Array
		for p_val: Variant in all_players:
			var p: RefCounted = p_val as RefCounted
			if p != null:
				update_player_location(int(p.get("player_id")), target_pos)
	else:
		update_player_location(player_id, target_pos)

	return {
		"success": true,
		"point_id": point_id,
		"display_name": str(pt.get("display_name")),
		"zone_id": int(pt.get("zone_id")),
		"position": target_pos,
	}


func get_mood_blend_for_position(world_pos: Vector3) -> float:
	if world_pos.x >= INTERIOR_X_THRESHOLD:
		return 0.0
	if world_pos.z <= 16.0:
		return 0.0
	var meadow_entry: float = clampf((world_pos.z - 16.0) / 20.0, 0.0, 1.0) * 0.65
	var deep_meadow: float = clampf((world_pos.z - 52.0) / 32.0, 0.0, 1.0) * 0.35
	var loc: Dictionary = resolve_location(world_pos)
	var subzone: Terms.SubzoneId = loc["subzone_id"] as Terms.SubzoneId
	if subzone in [Terms.SubzoneId.COLLAPSED_STATUE, Terms.SubzoneId.BRIAR_OVERLOOK, Terms.SubzoneId.MOSSY_HOLLOW_CAVE]:
		return maxf(0.90, clampf(meadow_entry + deep_meadow, 0.0, 1.0))
	return clampf(meadow_entry + deep_meadow, 0.0, 1.0)


func compute_zone_mood_blend() -> float:
	if player_positions.is_empty():
		return 0.0
	var total: float = 0.0
	var count: int = 0
	for key: Variant in player_positions.keys():
		var pos: Vector3 = player_positions[key] as Vector3
		total += get_mood_blend_for_position(pos)
		count += 1
	if count == 0:
		return 0.0
	return clampf(total / float(count), 0.0, 1.0)
