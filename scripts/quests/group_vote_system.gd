class_name GroupVoteSystem
extends RefCounted
## Resolves meaningful story decisions via group voting per design/multiplayer.md:
## - Every participating player gets 1 vote.
## - Majority determines the decision.
## - Ties trigger a re-vote round with the exact same choices.

signal vote_started(vote_id: String, prompt: String, options: Array)
signal vote_cast(vote_id: String, player_id: int, option_index: int)
signal vote_tie_revote(vote_id: String, round_number: int, options: Array)
signal vote_resolved(vote_id: String, winning_index: int, winning_option: Dictionary, round_number: int)

var vote_id: String = ""
var prompt: String = ""
var options: Array[Dictionary] = []
var eligible_player_ids: Array[int] = []
var votes: Dictionary = {} # player_id (int) -> option_index (int)
var round_number: int = 0
var is_tie_revote: bool = false
var is_active: bool = false
var winning_option_index: int = -1
var winning_option: Dictionary = {}


func _get_event_bus() -> Node:
	var ml: MainLoop = Engine.get_main_loop()
	if ml is SceneTree:
		return (ml as SceneTree).root.get_node_or_null("EventBus")
	return null


func _get_coop() -> Node:
	var ml: MainLoop = Engine.get_main_loop()
	if ml is SceneTree:
		return (ml as SceneTree).root.get_node_or_null("CoopSession")
	return null


func start_vote(
	p_vote_id: String,
	p_prompt: String,
	p_options: Array,
	p_participant_ids: Array[int] = []
) -> Dictionary:
	vote_id = p_vote_id
	prompt = p_prompt
	options = _normalize_options(p_options)
	eligible_player_ids = _resolve_participants(p_participant_ids)
	votes.clear()
	round_number = 1
	is_tie_revote = false
	is_active = options.size() > 0 and not eligible_player_ids.is_empty()
	winning_option_index = -1
	winning_option = {}

	vote_started.emit(vote_id, prompt, options.duplicate(true))
	var bus: Node = _get_event_bus()
	if bus != null:
		bus.emit_signal("story_vote_started", vote_id, prompt, options.duplicate(true))

	return get_state()


func _normalize_options(raw_options: Array) -> Array[Dictionary]:
	var normalized: Array[Dictionary] = []
	for i: int in range(raw_options.size()):
		var entry: Variant = raw_options[i]
		if entry is Dictionary:
			var d: Dictionary = (entry as Dictionary).duplicate(true)
			if not d.has("id"):
				d["id"] = "option_%d" % i
			if not d.has("label"):
				d["label"] = str(d.get("title", d["id"]))
			normalized.append(d)
		else:
			var text: String = str(entry)
			normalized.append({
				"id": text.to_lower().replace(" ", "_"),
				"label": text,
				"description": "",
			})
	return normalized


func _resolve_participants(p_participant_ids: Array[int]) -> Array[int]:
	var result: Array[int] = []
	if not p_participant_ids.is_empty():
		for pid: int in p_participant_ids:
			if not (pid in result):
				result.append(pid)
		return result
	var coop: Node = _get_coop()
	if coop != null:
		var all_players: Array = coop.call("get_all_players") as Array
		for prof_val: Variant in all_players:
			var prof: RefCounted = prof_val as RefCounted
			if prof != null:
				var pid: int = int(prof.get("player_id"))
				if not (pid in result):
					result.append(pid)
	if result.is_empty():
		result.append(0)
	return result


func _resolve_choice_index(choice_id_or_index: Variant) -> int:
	if typeof(choice_id_or_index) == TYPE_INT:
		var idx: int = int(choice_id_or_index)
		return idx if (idx >= 0 and idx < options.size()) else -1
	var target_id: String = str(choice_id_or_index)
	for i: int in range(options.size()):
		if str(options[i].get("id", "")) == target_id or str(options[i].get("label", "")) == target_id:
			return i
	return -1


func cast_vote(player_id: int, choice_id_or_index: Variant) -> Dictionary:
	if not is_active:
		return {"accepted": false, "reason": "no_active_vote"}
	if not (player_id in eligible_player_ids):
		return {"accepted": false, "reason": "ineligible_player"}
	if votes.has(player_id):
		return {"accepted": false, "reason": "already_voted"}

	var opt_idx: int = _resolve_choice_index(choice_id_or_index)
	if opt_idx < 0:
		return {"accepted": false, "reason": "invalid_option"}

	votes[player_id] = opt_idx
	vote_cast.emit(vote_id, player_id, opt_idx)

	var outcome: Dictionary = {
		"accepted": true,
		"player_id": player_id,
		"option_index": opt_idx,
		"resolved": false,
		"was_tie": false,
		"round_number": round_number,
	}

	if votes.size() >= eligible_player_ids.size():
		var res: Dictionary = resolve_round()
		outcome["resolved"] = bool(res.get("resolved", false))
		outcome["was_tie"] = bool(res.get("was_tie", false))
		outcome["winning_option_index"] = int(res.get("winning_option_index", -1))
		outcome["winning_option"] = res.get("winning_option", {})
		outcome["round_number"] = round_number

	return outcome


func resolve_round() -> Dictionary:
	if not is_active or options.is_empty():
		return {"resolved": false, "was_tie": false, "winning_option_index": -1}

	var counts: Array[int] = []
	for _i: int in range(options.size()):
		counts.append(0)

	for pid: Variant in votes.keys():
		var idx: int = int(votes[pid])
		if idx >= 0 and idx < counts.size():
			counts[idx] += 1

	var best_count: int = -1
	var leaders: Array[int] = []
	for i: int in range(counts.size()):
		if counts[i] > best_count:
			best_count = counts[i]
			leaders = [i]
		elif counts[i] == best_count:
			leaders.append(i)

	var bus: Node = _get_event_bus()

	# Any tie among top choices (or zero votes) triggers a re-vote with the exact same choices.
	if leaders.size() != 1 or best_count <= 0:
		round_number += 1
		is_tie_revote = true
		votes.clear()
		vote_tie_revote.emit(vote_id, round_number, options.duplicate(true))
		if bus != null:
			bus.emit_signal("story_vote_resolved", vote_id, -1, true)
			bus.emit_signal("story_vote_started", vote_id, prompt, options.duplicate(true))
		return {
			"resolved": false,
			"was_tie": true,
			"round_number": round_number,
			"winning_option_index": -1,
			"winning_option": {},
		}

	var winner_idx: int = leaders[0]
	winning_option_index = winner_idx
	winning_option = options[winner_idx].duplicate(true)
	is_active = false

	vote_resolved.emit(vote_id, winner_idx, winning_option.duplicate(true), round_number)
	if bus != null:
		bus.emit_signal("story_vote_resolved", vote_id, winner_idx, false)

	return {
		"resolved": true,
		"was_tie": false,
		"round_number": round_number,
		"winning_option_index": winner_idx,
		"winning_option": winning_option.duplicate(true),
	}


func get_vote_counts() -> Dictionary:
	var counts: Dictionary = {}
	for i: int in range(options.size()):
		counts[str(options[i].get("id", i))] = 0
	for pid: Variant in votes.keys():
		var idx: int = int(votes[pid])
		if idx >= 0 and idx < options.size():
			var opt_id: String = str(options[idx].get("id", idx))
			counts[opt_id] = int(counts.get(opt_id, 0)) + 1
	return counts


func get_state() -> Dictionary:
	return {
		"vote_id": vote_id,
		"prompt": prompt,
		"options": options.duplicate(true),
		"eligible_player_ids": eligible_player_ids.duplicate(),
		"votes": votes.duplicate(true),
		"round_number": round_number,
		"is_tie_revote": is_tie_revote,
		"is_active": is_active,
		"winning_option_index": winning_option_index,
		"winning_option_id": str(winning_option.get("id", "")),
		"winning_option": winning_option.duplicate(true),
	}
