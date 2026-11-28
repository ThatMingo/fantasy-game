class_name ZoneManager
extends Node
## Tracks each player's Zone/Subzone presence, personal discoveries, Fast Travel
## Point unlocks, and DayNightCycle zone mood blending.

var day_night_cycle: DayNightCycle = null
var subzone_regions: Array[Dictionary] = []

# player_id (int) -> Vector3
var player_positions: Dictionary = {}


func bind_day_night_cycle(cycle: DayNightCycle) -> void:
	day_night_cycle = cycle
	if day_night_cycle != null:
		day_night_cycle.set_target_zone_mood(compute_zone_mood_blend())


func register_subzone_regions(regions: Array[Dictionary]) -> void:
	for region: Dictionary in regions:
		subzone_regions.append(region.duplicate(true))


func clear_subzone_regions() -> void:
	subzone_regions.clear()


func resolve_location(world_pos: Vector3) -> Dictionary:
	# Main Zone occupies Z < 20.0; Sunlit Meadow occupies Z >= 20.0.
	if world_pos.z < 20.0:
		var subzone: Terms.SubzoneId = Terms.SubzoneId.SUNLIT_PLAZA
		if world_pos.x >= 10.0 and world_pos.z >= -20.0 and world_pos.z <= 14.0:
			subzone = Terms.SubzoneId.CANAL_TERRACE
		elif world_pos.z >= 10.0 and world_pos.x >= -10.0 and world_pos.x < 10.0:
			subzone = Terms.SubzoneId.ADVENTURERS_GATE
		elif world_pos.z >= 10.0 and world_pos.x < -10.0:
			subzone = Terms.SubzoneId.SUNLIT_PLAZA
		return {
			"zone_id": Terms.ZoneId.MAIN_ZONE,
			"subzone_id": subzone,
		}

	var meadow_subzone: Terms.SubzoneId = Terms.SubzoneId.NONE
	if world_pos.x >= -10.0 and world_pos.x <= 10.0 and world_pos.z >= 35.0 and world_pos.z <= 49.0:
		meadow_subzone = Terms.SubzoneId.CARAVAN_CAMP
	elif world_pos.x >= -36.0 and world_pos.x <= -14.0 and world_pos.z >= 54.0 and world_pos.z <= 74.0:
		meadow_subzone = Terms.SubzoneId.COLLAPSED_STATUE
	elif world_pos.x >= -15.0 and world_pos.x <= 15.0 and world_pos.z >= 79.0 and world_pos.z <= 100.0:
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

	player_positions[player_id] = world_pos

	var coop: Node = _get_autoload("CoopSession")
	var bus: Node = _get_autoload("EventBus")
	var profile: Variant = coop.call("get_player", player_id) if coop != null else null
	if profile != null:
		var discovered_zones: Array = profile.get("discovered_zones") as Array
		var discovered_subzones: Array = profile.get("discovered_subzones") as Array
		var display_name: String = str(profile.get("display_name"))

		var is_new_zone: bool = not (zone_id in discovered_zones)
		var is_new_subzone: bool = (subzone_id != Terms.SubzoneId.NONE) and not (subzone_id in discovered_subzones)

		coop.call("set_player_zone", player_id, zone_id, subzone_id)

		if subzone_id == Terms.SubzoneId.CARAVAN_CAMP:
			coop.call("record_personal_discovery", player_id, zone_id, subzone_id, "meadow_caravan_camp")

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

	if day_night_cycle != null:
		day_night_cycle.set_target_zone_mood(compute_zone_mood_blend())

	return resolved


func get_mood_blend_for_position(world_pos: Vector3) -> float:
	if world_pos.z <= 16.0:
		return 0.0
	var meadow_entry: float = clampf((world_pos.z - 16.0) / 20.0, 0.0, 1.0) * 0.65
	var deep_meadow: float = clampf((world_pos.z - 52.0) / 32.0, 0.0, 1.0) * 0.35
	var loc: Dictionary = resolve_location(world_pos)
	var subzone: Terms.SubzoneId = loc["subzone_id"] as Terms.SubzoneId
	if subzone == Terms.SubzoneId.COLLAPSED_STATUE or subzone == Terms.SubzoneId.BRIAR_OVERLOOK:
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
