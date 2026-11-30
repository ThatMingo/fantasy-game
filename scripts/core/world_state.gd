extends Node
## Shared world state: Zone Main Objective progression, pending Ability Rolls,
## Fast Travel Points & party respawn logic, Day/Night clock, Zone respawn &
## boss tracking, PvP/Training bounds, and Difficulty.


class FastTravelPointDef extends RefCounted:
	var id: String = ""
	var display_name: String = ""
	var zone_id: Terms.ZoneId = Terms.ZoneId.MAIN_ZONE
	var subzone_id: Terms.SubzoneId = Terms.SubzoneId.NONE
	var position: Vector3 = Vector3.ZERO
	var progress_order: int = 0


var main_objective_id: String = "clear_briar_overlook"
var main_objective_title: String = "Clear Briar Overlook"
var main_objective_progress: int = 0
var main_objective_target: int = 3
var main_objective_completed: bool = false

# player_id (int) -> Array[Dictionary] of pending Ability Rolls
var pending_ability_rolls: Dictionary = {}

# point_id (String) -> FastTravelPointDef
var fast_travel_points: Dictionary = {}

# Day/Night clock (0.0..24.0 hours, starting at 9:30 AM)
var time_of_day: float = 9.5
var day_length_seconds: float = 360.0
var time_scale: float = 1.0
var fast_forward_scale: float = 12.0
var is_fast_forward: bool = false

var difficulty: Terms.DifficultyMode = Terms.DifficultyMode.NORMAL
var is_paused: bool = false
var pause_shows_menu: bool = false
var defeated_enemy_ids: Dictionary = {}
var defeated_story_bosses: Dictionary = {}
var enemy_zone_map: Dictionary = {}
var zone_visit_counts: Dictionary = {}
var active_drops: Dictionary = {}

var pvp_arena_bounds: AABB = AABB(Vector3(-42.0, -2.0, -34.0), Vector3(20.0, 12.0, 20.0))
var training_grounds_bounds: AABB = AABB(Vector3(17.0, -1.0, -14.0), Vector3(11.0, 8.0, 18.0))


func _ready() -> void:
	reset_state()


func reset_state() -> void:
	main_objective_id = "clear_briar_overlook"
	main_objective_title = "Clear Briar Overlook"
	main_objective_progress = 0
	main_objective_target = 3
	main_objective_completed = false
	pending_ability_rolls.clear()
	defeated_enemy_ids.clear()
	defeated_story_bosses.clear()
	enemy_zone_map.clear()
	zone_visit_counts.clear()
	active_drops.clear()
	time_of_day = 9.5
	day_length_seconds = 360.0
	time_scale = 1.0
	is_fast_forward = false
	difficulty = Terms.DifficultyMode.NORMAL
	is_paused = false
	pause_shows_menu = false
	pvp_arena_bounds = AABB(Vector3(-42.0, -2.0, -34.0), Vector3(20.0, 12.0, 20.0))
	training_grounds_bounds = AABB(Vector3(17.0, -1.0, -14.0), Vector3(11.0, 8.0, 18.0))
	_register_default_fast_travel_points()


func _register_default_fast_travel_points() -> void:
	fast_travel_points.clear()
	register_fast_travel_point(
		"main_zone_gate",
		"Adventurers' Gate",
		Terms.ZoneId.MAIN_ZONE,
		Terms.SubzoneId.ADVENTURERS_GATE,
		Vector3(0.0, 0.0, 12.0),
		0
	)
	register_fast_travel_point(
		"meadow_caravan_camp",
		"Caravan Camp",
		Terms.ZoneId.SUNLIT_MEADOW,
		Terms.SubzoneId.CARAVAN_CAMP,
		Vector3(0.0, 0.0, 42.0),
		1
	)
	register_fast_travel_point(
		"riverside_camp",
		"Riverside Camp",
		Terms.ZoneId.SUNLIT_MEADOW,
		Terms.SubzoneId.RIVERSIDE_CAMP,
		Vector3(24.0, 0.0, 68.0),
		2
	)


func register_fast_travel_point(
	point_id: String,
	display_name: String,
	zone_id: Terms.ZoneId,
	subzone_id: Terms.SubzoneId,
	world_pos: Vector3,
	progress_order: int
) -> void:
	var point: FastTravelPointDef = FastTravelPointDef.new()
	point.id = point_id
	point.display_name = display_name
	point.zone_id = zone_id
	point.subzone_id = subzone_id
	point.position = world_pos
	point.progress_order = progress_order
	fast_travel_points[point_id] = point


func get_fast_travel_point(point_id: String) -> FastTravelPointDef:
	if fast_travel_points.has(point_id):
		var point: FastTravelPointDef = fast_travel_points[point_id]
		return point
	return null


func get_all_fast_travel_points() -> Array[FastTravelPointDef]:
	var list: Array[FastTravelPointDef] = []
	for key: String in fast_travel_points.keys():
		var point: FastTravelPointDef = fast_travel_points[key]
		list.append(point)
	list.sort_custom(func(a: FastTravelPointDef, b: FastTravelPointDef) -> bool:
		return a.progress_order < b.progress_order
	)
	return list


func get_respawn_position(progress_order: int = 999) -> Vector3:
	var best_point: FastTravelPointDef = null
	var best_order: int = -1

	var unlocked_ids: Dictionary = {}
	for profile: CoopSession.PlayerProfile in CoopSession.get_all_players():
		for ft_id: String in profile.discovered_fast_travel:
			unlocked_ids[ft_id] = true

	for key: String in fast_travel_points.keys():
		var point: FastTravelPointDef = fast_travel_points[key]
		if point.progress_order > progress_order:
			continue
		if not unlocked_ids.has(point.id):
			continue
		if point.progress_order >= best_order:
			best_order = point.progress_order
			best_point = point

	if best_point != null:
		return best_point.position

	# Fallback to Adventurers' Gate / earliest registered point without skipping ahead
	var all_points: Array[FastTravelPointDef] = get_all_fast_travel_points()
	for point: FastTravelPointDef in all_points:
		if point.progress_order <= progress_order:
			return point.position

	if not all_points.is_empty():
		return all_points[0].position
	return Vector3.ZERO


func register_enemy_zone(enemy_id: String, zone_id: Terms.ZoneId) -> void:
	if not enemy_id.is_empty():
		enemy_zone_map[enemy_id] = int(zone_id)


func mark_story_boss_defeated(boss_id: String) -> void:
	if not boss_id.is_empty():
		defeated_story_bosses[boss_id] = true


func is_story_boss_defeated(boss_id: String) -> bool:
	return defeated_story_bosses.has(boss_id)


func on_zone_left_and_reentered(zone_id: Terms.ZoneId) -> void:
	var z_key: int = int(zone_id)
	zone_visit_counts[z_key] = int(zone_visit_counts.get(z_key, 0)) + 1

	var to_clear: Array[String] = []
	for key: Variant in defeated_enemy_ids.keys():
		var e_id: String = str(key)
		if defeated_story_bosses.has(e_id):
			continue
		if enemy_zone_map.has(e_id):
			if int(enemy_zone_map[e_id]) == z_key:
				to_clear.append(e_id)
		elif typeof(defeated_enemy_ids[key]) == TYPE_INT:
			if int(defeated_enemy_ids[key]) == z_key:
				to_clear.append(e_id)
		elif zone_id != Terms.ZoneId.MAIN_ZONE:
			to_clear.append(e_id)

	for e_id: String in to_clear:
		defeated_enemy_ids.erase(e_id)


func set_pvp_arena_bounds(bounds: AABB) -> void:
	pvp_arena_bounds = bounds


func is_in_pvp_arena(world_pos: Vector3) -> bool:
	return pvp_arena_bounds.has_point(world_pos)


func set_training_grounds_bounds(bounds: AABB) -> void:
	training_grounds_bounds = bounds


func is_in_training_grounds(world_pos: Vector3) -> bool:
	return training_grounds_bounds.has_point(world_pos)


func can_change_difficulty(zone_id: Terms.ZoneId) -> bool:
	return zone_id == Terms.ZoneId.MAIN_ZONE


func set_main_objective_target(target: int) -> void:
	main_objective_target = maxi(1, target)
	main_objective_progress = clampi(main_objective_progress, 0, main_objective_target)
	EventBus.objective_updated.emit(
		main_objective_id,
		main_objective_title,
		main_objective_progress,
		main_objective_target,
		main_objective_completed
	)


func set_main_objective_progress(progress: int, target: int = -1) -> void:
	if target > 0:
		main_objective_target = target
	main_objective_progress = clampi(progress, 0, main_objective_target)
	var newly_completed: bool = (not main_objective_completed) and (main_objective_progress >= main_objective_target)
	if newly_completed:
		main_objective_completed = true
		_grant_zone_completion_rolls()
	EventBus.objective_updated.emit(
		main_objective_id,
		main_objective_title,
		main_objective_progress,
		main_objective_target,
		main_objective_completed
	)
	if newly_completed:
		EventBus.notification_banner.emit(
			"Main Objective Complete!",
			main_objective_title + " — Ability Roll ready when you choose.",
			Color(1.0, 0.84, 0.34)
		)


func advance_main_objective(amount: int = 1) -> void:
	if main_objective_completed:
		return
	set_main_objective_progress(main_objective_progress + maxi(0, amount))


func complete_main_objective() -> void:
	if main_objective_completed:
		return
	set_main_objective_progress(main_objective_target)


func _grant_zone_completion_rolls() -> void:
	# Award a non-intrusive pending Ability Roll per active player per design/gameplay-spec.md
	for profile: CoopSession.PlayerProfile in CoopSession.get_all_players():
		award_ability_roll(profile.player_id, "Zone Completion: " + main_objective_title)


func award_ability_roll(player_id: int, reason: String = "Ability Roll") -> void:
	var list: Array = []
	if pending_ability_rolls.has(player_id):
		list = pending_ability_rolls[player_id] as Array
	list.append({
		"reason": reason,
		"awarded_at_hour": time_of_day,
	})
	pending_ability_rolls[player_id] = list
	EventBus.ability_roll_ready.emit(player_id, reason, list.size())


func get_pending_ability_roll_count(player_id: int) -> int:
	if not pending_ability_rolls.has(player_id):
		return 0
	var list: Array = pending_ability_rolls[player_id] as Array
	return list.size()


func consume_pending_ability_roll(player_id: int) -> bool:
	if not pending_ability_rolls.has(player_id):
		return false
	var list: Array = pending_ability_rolls[player_id] as Array
	if list.is_empty():
		return false
	list.pop_front()
	pending_ability_rolls[player_id] = list
	return true


func advance_time(delta: float) -> void:
	if delta <= 0.0 or day_length_seconds <= 0.0:
		return
	var hours_per_second: float = 24.0 / day_length_seconds
	var next_hour: float = fposmod(time_of_day + delta * hours_per_second * time_scale, 24.0)
	time_of_day = next_hour
	EventBus.time_of_day_changed.emit(time_of_day)


func set_time_of_day(hours: float) -> void:
	time_of_day = fposmod(hours, 24.0)
	EventBus.time_of_day_changed.emit(time_of_day)


func toggle_fast_forward() -> bool:
	is_fast_forward = not is_fast_forward
	time_scale = fast_forward_scale if is_fast_forward else 1.0
	EventBus.time_fast_forward_toggled.emit(is_fast_forward, time_scale)
	return is_fast_forward


func is_night() -> bool:
	return time_of_day < 6.0 or time_of_day >= 20.0


func get_time_formatted() -> String:
	var total_minutes: int = int(floor(time_of_day * 60.0)) % (24 * 60)
	var h: int = int(total_minutes / 60.0)
	var m: int = total_minutes % 60
	return "%02d:%02d" % [h, m]


func set_paused(paused: bool, source_player_id: int = 0, show_pause_menu: bool = true) -> void:
	var next_show_menu: bool = paused and show_pause_menu
	if is_paused == paused and pause_shows_menu == next_show_menu:
		return
	is_paused = paused
	pause_shows_menu = next_show_menu
	EventBus.pause_toggled.emit(is_paused, source_player_id)
