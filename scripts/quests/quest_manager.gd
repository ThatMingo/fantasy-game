class_name QuestManager
extends RefCounted
## Manages the Story Arc 1 Main Quest ("The Whispering Blight"), interconnected
## Main Story Quests, one-time Side Quests, shared multiplayer progression,
## Helping Friends rules (no duplicate one-time rewards), general objective
## hint areas, and GroupVoteSystem story choices.

signal quest_started(quest_id: String)
signal quest_progressed(quest_id: String, objective_id: String, progress: int, target: int)
signal quest_completed(quest_id: String, summary: Dictionary)

const MAIN_QUEST_ID: String = "mq_whispering_blight"
const MAIN_QUEST_TITLE: String = "Story Arc 1: The Whispering Blight"

var vote_system: GroupVoteSystem = GroupVoteSystem.new()
var _quest_defs: Dictionary = {}
var _quest_states: Dictionary = {} # quest_id -> {status, objectives:{id:{progress,target}}, story_choice}


func _init() -> void:
	_register_default_quests()
	var cb: Callable = Callable(self, "_on_vote_system_resolved")
	if not vote_system.vote_resolved.is_connected(cb):
		vote_system.vote_resolved.connect(cb)


func _on_vote_system_resolved(
	resolved_vote_id: String,
	_winning_index: int,
	winning_option: Dictionary,
	_round_number: int
) -> void:
	var choice_id: String = str(winning_option.get("id", ""))
	if choice_id.is_empty():
		return
	for q_id: Variant in _quest_defs.keys():
		var def: Dictionary = _quest_defs[q_id] as Dictionary
		if not def.has("story_vote"):
			continue
		var sv: Dictionary = def["story_vote"] as Dictionary
		if str(sv.get("vote_id", "")) != resolved_vote_id:
			continue
		var quest_id: String = str(q_id)
		var state: Dictionary = _ensure_quest_state(quest_id)
		if str(state.get("status", "")) == "completed" and not str(state.get("story_choice", "")).is_empty():
			return
		state["story_choice"] = choice_id
		advance_objective(quest_id, "shrine_choice", 1, -1, vote_system.eligible_player_ids)
		return


func _get_autoload(node_name: String) -> Node:
	var ml: MainLoop = Engine.get_main_loop()
	if ml is SceneTree:
		return (ml as SceneTree).root.get_node_or_null(node_name)
	return null


func _register_default_quests() -> void:
	_quest_defs.clear()
	_quest_states.clear()

	_quest_defs["msq_1_road_to_meadow"] = {
		"id": "msq_1_road_to_meadow",
		"main_quest_id": MAIN_QUEST_ID,
		"is_main_story": true,
		"title": "Road to Sunlit Meadow",
		"description": "Meet Caravan Scout Rowan at Caravan Camp and inspect the ancient runes at Collapsed Statue Glade.",
		"zone_id": Terms.ZoneId.SUNLIT_MEADOW,
		"next_quest_id": "msq_2_briar_overlook",
		"objectives": [
			{
				"id": "meet_scout",
				"title": "Speak with Caravan Scout Rowan at Caravan Camp",
				"target": 1,
				"hint_center": Vector3(0.0, 0.0, 42.0),
				"hint_radius": 9.0,
				"hint_label": "Caravan Camp",
			},
			{
				"id": "inspect_runes",
				"title": "Investigate the ancient runes near Collapsed Statue Glade",
				"target": 1,
				"hint_center": Vector3(-24.0, 0.0, 64.0),
				"hint_radius": 12.0,
				"hint_label": "Western Meadow Glade",
			},
		],
		"rewards": {
			"gold": 60,
			"xp": 80,
		},
	}

	_quest_defs["msq_2_briar_overlook"] = {
		"id": "msq_2_briar_overlook",
		"main_quest_id": MAIN_QUEST_ID,
		"is_main_story": true,
		"title": "Shadow Over Briar Overlook",
		"description": "Defeat the Briar Warden at Briar Overlook, then decide the fate of the Overlook Shrine.",
		"zone_id": Terms.ZoneId.SUNLIT_MEADOW,
		"next_quest_id": "",
		"story_vote": {
			"vote_id": "briar_shrine_choice",
			"prompt": "The Briar Warden has fallen. How should the Overlook Shrine be tended?",
			"options": [
				{
					"id": "purify_shrine",
					"label": "Purify the Shrine",
					"description": "Cleanse the twilight blight completely so wildflowers reclaim the plateau.",
				},
				{
					"id": "seal_roots",
					"label": "Seal the Briar Roots",
					"description": "Bind the ancient roots to study their magic safely from the capital.",
				},
			],
		},
		"objectives": [
			{
				"id": "clear_overlook",
				"title": "Clear Briar Overlook and defeat the Briar Warden",
				"target": 3,
				"hint_center": Vector3(0.0, 1.4, 90.0),
				"hint_radius": 14.0,
				"hint_label": "Briar Overlook Plateau",
			},
			{
				"id": "shrine_choice",
				"title": "Resolve the Overlook Shrine story choice",
				"target": 1,
				"hint_center": Vector3(0.0, 1.4, 94.5),
				"hint_radius": 8.0,
				"hint_label": "Overlook Shrine",
			},
		],
		"rewards": {
			"gold": 150,
			"xp": 180,
			"reroll_tokens": 1,
		},
	}

	_quest_defs["sq_lost_crate"] = {
		"id": "sq_lost_crate",
		"main_quest_id": "",
		"is_main_story": false,
		"title": "The Lost Guild Cargo",
		"description": "Search the eastern orchards around Whispering Orchard to recover missing Merchants' Guild cargo.",
		"zone_id": Terms.ZoneId.SUNLIT_MEADOW,
		"next_quest_id": "",
		"objectives": [
			{
				"id": "recover_crate",
				"title": "Search near Whispering Orchard for the lost cargo",
				"target": 1,
				"hint_center": Vector3(26.0, 0.0, 56.0),
				"hint_radius": 14.0,
				"hint_label": "Whispering Orchard Vicinity",
			},
		],
		"rewards": {
			"gold": 55,
			"xp": 65,
		},
	}

	_quest_defs["sq_mossy_relic"] = {
		"id": "sq_mossy_relic",
		"main_quest_id": "",
		"is_main_story": false,
		"title": "Relic of Mossy Hollow",
		"description": "Explore the glowing caverns of Mossy Hollow Cave and retrieve an ancient carving.",
		"zone_id": Terms.ZoneId.SUNLIT_MEADOW,
		"next_quest_id": "",
		"objectives": [
			{
				"id": "retrieve_carving",
				"title": "Explore Mossy Hollow Cave for the ancient carving",
				"target": 1,
				"hint_center": Vector3(30.0, 0.0, 82.0),
				"hint_radius": 14.0,
				"hint_label": "South-East Cavern Area",
			},
		],
		"rewards": {
			"gold": 90,
			"xp": 110,
			"recipe_id": "recipe_moss_warden_cloak",
			"reroll_tokens": 1,
		},
	}


func get_quest_def(quest_id: String) -> Dictionary:
	if _quest_defs.has(quest_id):
		return (_quest_defs[quest_id] as Dictionary).duplicate(true)
	return {}


func get_all_quest_defs() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for q_id: String in ["msq_1_road_to_meadow", "msq_2_briar_overlook", "sq_lost_crate", "sq_mossy_relic"]:
		if _quest_defs.has(q_id):
			list.append((_quest_defs[q_id] as Dictionary).duplicate(true))
	return list


func _ensure_quest_state(quest_id: String) -> Dictionary:
	if _quest_states.has(quest_id):
		return _quest_states[quest_id] as Dictionary
	if not _quest_defs.has(quest_id):
		return {}
	var def: Dictionary = _quest_defs[quest_id] as Dictionary
	var obj_map: Dictionary = {}
	for obj_spec: Variant in def.get("objectives", []):
		if obj_spec is Dictionary:
			var o_dict: Dictionary = obj_spec as Dictionary
			var o_id: String = str(o_dict.get("id", ""))
			obj_map[o_id] = {
				"progress": 0,
				"target": maxi(1, int(o_dict.get("target", 1))),
			}
	var state: Dictionary = {
		"quest_id": quest_id,
		"status": "available",
		"objectives": obj_map,
		"story_choice": "",
	}
	_quest_states[quest_id] = state
	return state


func _resolve_participants(participant_ids: Array[int]) -> Array:
	var coop: Node = _get_autoload("CoopSession")
	if coop == null:
		return []
	var profiles: Array = []
	if participant_ids.is_empty():
		profiles = coop.call("get_all_players") as Array
	else:
		for pid: int in participant_ids:
			var prof: Variant = coop.call("get_player", pid)
			if prof != null:
				profiles.append(prof)
	return profiles


func _compute_totals(state: Dictionary) -> Vector2i:
	var prog: int = 0
	var targ: int = 0
	var objs: Dictionary = state.get("objectives", {}) as Dictionary
	for o_key: Variant in objs.keys():
		var o: Dictionary = objs[o_key] as Dictionary
		prog += int(o.get("progress", 0))
		targ += int(o.get("target", 1))
	return Vector2i(prog, maxi(1, targ))


func _sync_profiles_active_quest(quest_id: String, state: Dictionary, participant_ids: Array[int] = []) -> void:
	var profiles: Array = _resolve_participants(participant_ids)
	var totals: Vector2i = _compute_totals(state)
	var status_str: String = str(state.get("status", "active"))
	for prof_val: Variant in profiles:
		var prof: RefCounted = prof_val as RefCounted
		if prof == null:
			continue
		var completed_list: Array = prof.get("completed_quests") as Array
		var active_map: Dictionary = prof.get("active_quests") as Dictionary
		if status_str == "completed":
			active_map.erase(quest_id)
		elif not (quest_id in completed_list):
			active_map[quest_id] = {
				"status": status_str,
				"progress": totals.x,
				"target": totals.y,
				"objectives": (state.get("objectives", {}) as Dictionary).duplicate(true),
			}


func start_quest(quest_id: String, participant_ids: Array[int] = []) -> bool:
	if not _quest_defs.has(quest_id):
		return false
	var state: Dictionary = _ensure_quest_state(quest_id)
	if str(state.get("status", "")) == "active":
		_sync_profiles_active_quest(quest_id, state, participant_ids)
		return true

	# Reset objectives when starting fresh (including when helping a friend on a quest!)
	var objs: Dictionary = state.get("objectives", {}) as Dictionary
	for o_key: Variant in objs.keys():
		(objs[o_key] as Dictionary)["progress"] = 0
	state["status"] = "active"
	state["story_choice"] = ""

	_sync_profiles_active_quest(quest_id, state, participant_ids)
	var totals: Vector2i = _compute_totals(state)
	var bus: Node = _get_autoload("EventBus")
	if bus != null:
		bus.emit_signal("quest_updated", quest_id, "active", totals.x, totals.y)
	quest_started.emit(quest_id)
	return true


func advance_objective(
	quest_id: String,
	objective_id: String,
	amount: int = 1,
	_acting_player_id: int = -1,
	participant_ids: Array[int] = []
) -> Dictionary:
	if not _quest_defs.has(quest_id) or amount <= 0:
		return {"updated": false}
	var state: Dictionary = _ensure_quest_state(quest_id)
	if str(state.get("status", "")) == "available":
		start_quest(quest_id, participant_ids)
		state = _ensure_quest_state(quest_id)

	var objs: Dictionary = state.get("objectives", {}) as Dictionary
	var resolved_obj_id: String = objective_id
	if not objs.has(resolved_obj_id):
		if quest_id == "sq_lost_crate" and objective_id == "recover_crates" and objs.has("recover_crate"):
			resolved_obj_id = "recover_crate"
		elif quest_id == "sq_mossy_relic" and objective_id == "find_relic" and objs.has("retrieve_carving"):
			resolved_obj_id = "retrieve_carving"
		else:
			return {"updated": false}

	var obj: Dictionary = objs[resolved_obj_id] as Dictionary
	var prev: int = int(obj.get("progress", 0))
	var targ: int = int(obj.get("target", 1))
	var next_val: int = clampi(prev + amount, 0, targ)
	obj["progress"] = next_val

	# Sync Briar Overlook kill objective with WorldState.main_objective_* when applicable
	if quest_id == "msq_2_briar_overlook" and objective_id == "clear_overlook":
		var ws: Node = _get_autoload("WorldState")
		if ws != null and int(ws.get("main_objective_progress")) < next_val:
			ws.call("set_main_objective_progress", next_val, targ)

	_sync_profiles_active_quest(quest_id, state, participant_ids)
	var totals: Vector2i = _compute_totals(state)
	var bus: Node = _get_autoload("EventBus")
	if bus != null:
		bus.emit_signal("quest_updated", quest_id, str(state.get("status", "active")), totals.x, totals.y)
	quest_progressed.emit(quest_id, resolved_obj_id, next_val, targ)

	var all_done: bool = _all_objectives_complete(state)
	var comp_summary: Dictionary = {}
	if all_done and str(state.get("status", "")) != "completed":
		comp_summary = complete_quest(quest_id, participant_ids, str(state.get("story_choice", "")))

	return {
		"updated": true,
		"quest_id": quest_id,
		"objective_id": resolved_obj_id,
		"progress": next_val,
		"target": targ,
		"completed": str(state.get("status", "")) == "completed",
		"completion_summary": comp_summary,
	}


func sync_world_main_objective(progress: int, target: int = 3, participant_ids: Array[int] = []) -> Dictionary:
	var state: Dictionary = _ensure_quest_state("msq_2_briar_overlook")
	if str(state.get("status", "")) == "available":
		start_quest("msq_2_briar_overlook", participant_ids)
	var objs: Dictionary = state.get("objectives", {}) as Dictionary
	if objs.has("clear_overlook"):
		var obj: Dictionary = objs["clear_overlook"] as Dictionary
		var clamped_target: int = maxi(1, target)
		obj["target"] = clamped_target
		obj["progress"] = clampi(progress, 0, clamped_target)
		_sync_profiles_active_quest("msq_2_briar_overlook", state, participant_ids)
		var totals: Vector2i = _compute_totals(state)
		var bus: Node = _get_autoload("EventBus")
		if bus != null:
			bus.emit_signal("quest_updated", "msq_2_briar_overlook", str(state.get("status", "active")), totals.x, totals.y)
		quest_progressed.emit("msq_2_briar_overlook", "clear_overlook", int(obj["progress"]), clamped_target)
	return get_quest_state("msq_2_briar_overlook")


func start_story_choice_vote(quest_id: String, participant_ids: Array[int] = []) -> Dictionary:
	var def: Dictionary = get_quest_def(quest_id)
	if def.is_empty() or not def.has("story_vote"):
		return {}
	if str(_ensure_quest_state(quest_id).get("status", "")) == "available":
		start_quest(quest_id, participant_ids)
	var sv: Dictionary = def["story_vote"] as Dictionary
	var raw_opts: Array = sv.get("options", []) as Array
	return vote_system.start_vote(
		str(sv.get("vote_id", quest_id + "_vote")),
		str(sv.get("prompt", "Choose an outcome:")),
		raw_opts,
		participant_ids
	)


func cast_story_vote(quest_id: String, player_id: int, choice_id_or_index: Variant, participant_ids: Array[int] = []) -> Dictionary:
	var result: Dictionary = vote_system.cast_vote(player_id, choice_id_or_index)
	if bool(result.get("resolved", false)):
		var winning_opt: Dictionary = result.get("winning_option", {}) as Dictionary
		var choice_id: String = str(winning_opt.get("id", ""))
		var state: Dictionary = _ensure_quest_state(quest_id)
		state["story_choice"] = choice_id
		advance_objective(quest_id, "shrine_choice", 1, player_id, participant_ids)
		result["story_choice"] = choice_id
	return result


func _all_objectives_complete(state: Dictionary) -> bool:
	var objs: Dictionary = state.get("objectives", {}) as Dictionary
	if objs.is_empty():
		return false
	for o_key: Variant in objs.keys():
		var o: Dictionary = objs[o_key] as Dictionary
		if int(o.get("progress", 0)) < int(o.get("target", 1)):
			return false
	return true


func complete_quest(
	quest_id: String,
	participant_ids: Array[int] = [],
	story_outcome: String = ""
) -> Dictionary:
	if not _quest_defs.has(quest_id):
		return {"completed": false}

	var def: Dictionary = _quest_defs[quest_id] as Dictionary
	var state: Dictionary = _ensure_quest_state(quest_id)
	state["status"] = "completed"
	if not story_outcome.is_empty():
		state["story_choice"] = story_outcome

	var rewards: Dictionary = def.get("rewards", {}) as Dictionary
	var reward_gold: int = maxi(0, int(rewards.get("gold", 25)))
	var reward_xp: int = maxi(0, int(rewards.get("xp", 30)))
	var reward_tokens: int = maxi(0, int(rewards.get("reroll_tokens", 0)))
	var reward_recipe: String = str(rewards.get("recipe_id", ""))

	var rewarded_players: Array[int] = []
	var helped_without_rewards: Array[int] = []

	var profiles: Array = _resolve_participants(participant_ids)
	for prof_val: Variant in profiles:
		var prof: RefCounted = prof_val as RefCounted
		if prof == null:
			continue
		var pid: int = int(prof.get("player_id"))
		var completed_list: Array = prof.get("completed_quests") as Array
		var active_map: Dictionary = prof.get("active_quests") as Dictionary
		active_map.erase(quest_id)

		if quest_id in completed_list:
			# Helping friends rule: allowed to participate, no duplicate one-time rewards!
			helped_without_rewards.append(pid)
			continue

		completed_list.append(quest_id)
		prof.set("gold", int(prof.get("gold")) + reward_gold)
		_grant_xp_to_profile(prof, reward_xp)
		if reward_tokens > 0:
			prof.set("reroll_tokens", int(prof.get("reroll_tokens")) + reward_tokens)
		if not reward_recipe.is_empty():
			var recipes: Array = prof.get("learned_recipes") as Array
			if not (reward_recipe in recipes):
				recipes.append(reward_recipe)
		rewarded_players.append(pid)

	var totals: Vector2i = _compute_totals(state)
	var bus: Node = _get_autoload("EventBus")
	if bus != null:
		bus.emit_signal("quest_updated", quest_id, "completed", totals.y, totals.y)
		bus.emit_signal(
			"notification_banner",
			"Quest Completed: " + str(def.get("title", quest_id)),
			"+%d Gold, +%d XP" % [reward_gold, reward_xp],
			Color(0.96, 0.80, 0.34)
		)

	var next_id: String = str(def.get("next_quest_id", ""))
	if not next_id.is_empty() and _quest_defs.has(next_id):
		start_quest(next_id, participant_ids)

	var summary: Dictionary = {
		"completed": true,
		"quest_id": quest_id,
		"story_choice": str(state.get("story_choice", "")),
		"reward_gold": reward_gold,
		"reward_xp": reward_xp,
		"rewarded_players": rewarded_players,
		"helped_without_rewards": helped_without_rewards,
	}
	quest_completed.emit(quest_id, summary)
	return summary


func _grant_xp_to_profile(profile: RefCounted, xp_amount: int) -> void:
	if profile == null or xp_amount <= 0:
		return
	if ResourceLoader.exists("res://scripts/progression/character_progression.gd"):
		var prog_script: GDScript = load("res://scripts/progression/character_progression.gd") as GDScript
		if prog_script != null:
			prog_script.call("grant_xp", profile, xp_amount)
			return
	profile.set("xp", int(profile.get("xp")) + xp_amount)


func is_quest_completed_by(player_id: int, quest_id: String) -> bool:
	var coop: Node = _get_autoload("CoopSession")
	if coop == null:
		return false
	var prof: RefCounted = coop.call("get_player", player_id) as RefCounted
	if prof == null:
		return false
	var completed_list: Array = prof.get("completed_quests") as Array
	return quest_id in completed_list


func get_quest_state(quest_id: String) -> Dictionary:
	return _ensure_quest_state(quest_id).duplicate(true)


func get_objective_hint_area(quest_id: String) -> Dictionary:
	if not _quest_defs.has(quest_id):
		return {}
	var def: Dictionary = _quest_defs[quest_id] as Dictionary
	var state: Dictionary = _ensure_quest_state(quest_id)
	var objs: Array = def.get("objectives", []) as Array
	var obj_states: Dictionary = state.get("objectives", {}) as Dictionary

	for obj_val: Variant in objs:
		if obj_val is Dictionary:
			var obj_def: Dictionary = obj_val as Dictionary
			var o_id: String = str(obj_def.get("id", ""))
			var o_state: Dictionary = obj_states.get(o_id, {}) as Dictionary
			if int(o_state.get("progress", 0)) < int(obj_def.get("target", 1)):
				return {
					"quest_id": quest_id,
					"objective_id": o_id,
					"zone_id": int(def.get("zone_id", int(Terms.ZoneId.SUNLIT_MEADOW))),
					"center": obj_def.get("hint_center", Vector3.ZERO),
					"radius": float(obj_def.get("hint_radius", 12.0)),
					"label": str(obj_def.get("hint_label", def.get("title", quest_id))),
					"is_approximate": true,
				}
	return {}


func get_active_quest_hint_areas() -> Array[Dictionary]:
	var areas: Array[Dictionary] = []
	for q_id: Variant in _quest_states.keys():
		var st: Dictionary = _quest_states[q_id] as Dictionary
		if str(st.get("status", "")) == "active":
			var area: Dictionary = get_objective_hint_area(str(q_id))
			if not area.is_empty():
				areas.append(area)
	return areas


func get_main_quest_progress() -> Dictionary:
	var msq_ids: Array[String] = ["msq_1_road_to_meadow", "msq_2_briar_overlook"]
	var done_count: int = 0
	var active_id: String = ""
	for msq_id: String in msq_ids:
		var st: Dictionary = _ensure_quest_state(msq_id)
		var status_str: String = str(st.get("status", "available"))
		if status_str == "completed":
			done_count += 1
		elif active_id.is_empty():
			active_id = msq_id
	return {
		"main_quest_id": MAIN_QUEST_ID,
		"title": MAIN_QUEST_TITLE,
		"completed_steps": done_count,
		"total_steps": msq_ids.size(),
		"active_msq_id": active_id,
		"is_arc_chapter_complete": done_count >= msq_ids.size(),
	}
