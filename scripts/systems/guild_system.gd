class_name GuildSystem
extends RefCounted
## Main Zone Guilds & repeatable Guild Contracts:
## - Adventurers' Guild, Merchants' Guild, and Tradesfolk Guild (voluntary membership)
## - Lore entries for smaller specialized guilds across the world
## - Repeatable Guild Contracts (quick jobs to substantial missions) with credible
##   in-world advisor difficulty assessments, progress tracking, and Gold/XP/material rewards.

const META_CONTRACT_COMPLETIONS: String = "guild_contract_completions"

var _guilds: Dictionary = {}
var _minor_guilds_lore: Array[Dictionary] = []
var _contracts: Dictionary = {}
var _inv_mgr: InventoryManager = InventoryManager.new()


func _init(inv_mgr: InventoryManager = null) -> void:
	if inv_mgr != null:
		_inv_mgr = inv_mgr
	_build_guilds()
	_build_minor_guilds_lore()
	_build_contracts()


static func _autoload(node_name: String) -> Node:
	return InventoryManager._autoload(node_name)


static func can_practice_profession_without_guild() -> bool:
	## Guild membership is voluntary; players can craft, trade, and practice
	## professions freely regardless of membership.
	return true


func _build_guilds() -> void:
	_guilds.clear()
	_guilds[int(Terms.GuildId.ADVENTURERS_GUILD)] = {
		"guild_id": Terms.GuildId.ADVENTURERS_GUILD,
		"name": Terms.guild_name(Terms.GuildId.ADVENTURERS_GUILD),
		"hall_location": "Guildhall Quarter, Main Zone",
		"focus": "Combat, scouting, monster bounties, and Zone expeditions.",
		"steward": "Warden Rowan",
		"membership_voluntary": true,
	}
	_guilds[int(Terms.GuildId.MERCHANTS_GUILD)] = {
		"guild_id": Terms.GuildId.MERCHANTS_GUILD,
		"name": Terms.guild_name(Terms.GuildId.MERCHANTS_GUILD),
		"hall_location": "Market Quarter Exchange, Main Zone",
		"focus": "Commerce, caravan routes, rare goods recovery, and supply deliveries.",
		"steward": "Factor Maris",
		"membership_voluntary": true,
	}
	_guilds[int(Terms.GuildId.TRADESFOLK_GUILD)] = {
		"guild_id": Terms.GuildId.TRADESFOLK_GUILD,
		"name": Terms.guild_name(Terms.GuildId.TRADESFOLK_GUILD),
		"hall_location": "Artisan Terrace, Main Zone",
		"focus": "Blacksmiths, carpenters, tailors, farmers, bakers, and innkeepers.",
		"steward": "Master Alder",
		"membership_voluntary": true,
	}


func _build_minor_guilds_lore() -> void:
	_minor_guilds_lore = [
		{
			"id": "cartographers_circle",
			"name": "Cartographers' Circle",
			"summary": "Surveyors who sketch caravan roads and keep approximate Zone previews up to date.",
			"rumor": "They say a Circle surveyor still keeps inkstones near the Collapsed Statue.",
		},
		{
			"id": "lanternwrights_order",
			"name": "Lanternwrights' Order",
			"summary": "Tinkers and glassblowers maintaining the capital's dusk-lit street lanterns and waystone lamps.",
			"rumor": "Their amber oil burns cleanly even through Whispering Woods mist.",
		},
		{
			"id": "herbwardens_society",
			"name": "Herbwardens' Society",
			"summary": "Botanists and field apothecaries cultivating meadow blooms for healing tonics and poultices.",
			"rumor": "They trade dried briar-sage with the innkeepers before winter caravans arrive.",
		},
		{
			"id": "bellfounders_fellowship",
			"name": "Bellfounders' Fellowship",
			"summary": "Brass-casters and clockmakers responsible for the capital watchbells and Guildhall chimes.",
			"rumor": "Every Adventurers' Gate chime was cast by the same three foundry masters.",
		},
	]


func _build_contracts() -> void:
	_contracts.clear()
	var defs: Array[Dictionary] = [
		{
			"id": "adv_meadow_patrol",
			"guild_id": Terms.GuildId.ADVENTURERS_GUILD,
			"title": "Sunlit Meadow Perimeter Sweep",
			"scope": "quick_job",
			"target_zone": Terms.ZoneId.SUNLIT_MEADOW,
			"target": 3,
			"objective": "Clear aggressive meadow beasts threatening the caravan road.",
			"difficulty_assessment": "Advisor's Assessment: Suitable for newer adventurers—creatures along the outer road rarely ambush in large packs, though carrying a potion charge is wise.",
			"reward_gold": 35,
			"reward_xp": 45,
			"reward_materials": {"iron_ingot": 1, "meadow_herb": 2},
		},
		{
			"id": "adv_briar_warden_hunt",
			"guild_id": Terms.GuildId.ADVENTURERS_GUILD,
			"title": "Briar Overlook Expedition",
			"scope": "substantial_mission",
			"target_zone": Terms.ZoneId.SUNLIT_MEADOW,
			"target": 1,
			"objective": "Defeat the Briar Warden overlooking the western ruins.",
			"difficulty_assessment": "Advisor's Assessment: Seasoned hands strongly advised—the Briar Warden strikes hard enough to stagger unguarded fighters; bring upgraded gear or trusted companions.",
			"reward_gold": 110,
			"reward_xp": 140,
			"reward_materials": {"ember_shard": 2, "iron_ingot": 3},
		},
		{
			"id": "merch_caravan_tally",
			"guild_id": Terms.GuildId.MERCHANTS_GUILD,
			"title": "Caravan Camp Supply Escort",
			"scope": "quick_job",
			"target_zone": Terms.ZoneId.SUNLIT_MEADOW,
			"target": 2,
			"objective": "Verify safe passage and deliver waybill satchels to Caravan Camp.",
			"difficulty_assessment": "Advisor's Assessment: Light risk along well-trod wagon tracks—keep an eye on roadside thickets at dusk and avoid straying into deep ravines.",
			"reward_gold": 50,
			"reward_xp": 35,
			"reward_materials": {"briar_fiber": 2},
		},
		{
			"id": "merch_lost_ledgers",
			"guild_id": Terms.GuildId.MERCHANTS_GUILD,
			"title": "Recovered Timber & Dye Shipment",
			"scope": "substantial_mission",
			"target_zone": Terms.ZoneId.WHISPERING_WOODS,
			"target": 4,
			"objective": "Recover missing guild crates from Whispering Orchard raiders.",
			"difficulty_assessment": "Advisor's Assessment: Moderate hazard in shadowed clearings—raiders flank from cover, so watch your footing and consider elemental or ranged coverage.",
			"reward_gold": 95,
			"reward_xp": 90,
			"reward_materials": {"moon_thread": 2, "oak_timber": 3},
		},
		{
			"id": "trade_timber_gather",
			"guild_id": Terms.GuildId.TRADESFOLK_GUILD,
			"title": "Artisan Timber & Herb Stocking",
			"scope": "quick_job",
			"target_zone": Terms.ZoneId.SUNLIT_MEADOW,
			"target": 3,
			"objective": "Gather seasoned oak branches and fresh herbs for capital workshops.",
			"difficulty_assessment": "Advisor's Assessment: Straightforward gathering work near peaceful clearings—little danger unless you wander unescorted into thorn boar territory.",
			"reward_gold": 30,
			"reward_xp": 40,
			"reward_materials": {"oak_timber": 3, "meadow_herb": 3},
		},
		{
			"id": "trade_forge_coals",
			"guild_id": Terms.GuildId.TRADESFOLK_GUILD,
			"title": "Ember Kiln Mineral Order",
			"scope": "substantial_mission",
			"target_zone": Terms.ZoneId.ASHEN_RIDGE,
			"target": 4,
			"objective": "Collect high-heat ore clusters for the Royal Blacksmith and Guildhall.",
			"difficulty_assessment": "Advisor's Assessment: Demanding work in scorched terrain—pack fire-resistant equipment and prepare for lingering heat hazards and armored foes.",
			"reward_gold": 105,
			"reward_xp": 115,
			"reward_materials": {"iron_ingot": 4, "ember_shard": 2},
		},
	]
	for d: Dictionary in defs:
		_contracts[str(d["id"])] = d


func get_all_guilds() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for gid: int in [
		int(Terms.GuildId.ADVENTURERS_GUILD),
		int(Terms.GuildId.MERCHANTS_GUILD),
		int(Terms.GuildId.TRADESFOLK_GUILD),
	]:
		if _guilds.has(gid):
			list.append((_guilds[gid] as Dictionary).duplicate(true))
	return list


func get_guild_info(guild_id: Terms.GuildId) -> Dictionary:
	var key: int = int(guild_id)
	if _guilds.has(key):
		return (_guilds[key] as Dictionary).duplicate(true)
	return {}


func get_minor_guilds_lore() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for entry: Dictionary in _minor_guilds_lore:
		list.append(entry.duplicate(true))
	return list


func is_guild_member(profile: RefCounted, guild_id: Terms.GuildId) -> bool:
	if profile == null or guild_id == Terms.GuildId.NONE:
		return false
	var memberships: Array = profile.get("guild_memberships") as Array
	return int(guild_id) in memberships


func get_joined_guilds(profile: RefCounted) -> Array[Terms.GuildId]:
	var result: Array[Terms.GuildId] = []
	if profile == null:
		return result
	var memberships: Array = profile.get("guild_memberships") as Array
	for val: Variant in memberships:
		var gid: Terms.GuildId = int(val) as Terms.GuildId
		if gid != Terms.GuildId.NONE:
			result.append(gid)
	return result


func join_guild(profile: RefCounted, guild_id: Terms.GuildId) -> Dictionary:
	if profile == null or guild_id == Terms.GuildId.NONE or not _guilds.has(int(guild_id)):
		return {"success": false, "reason": "invalid_guild"}
	var memberships: Array = profile.get("guild_memberships") as Array
	var gid_int: int = int(guild_id)
	if gid_int in memberships:
		return {"success": true, "already_member": true, "guild_id": gid_int}
	memberships.append(gid_int)
	var gname: String = Terms.guild_name(guild_id)
	var eb: Node = _autoload("EventBus")
	if eb != null:
		eb.emit_signal("sfx_requested", "ui_confirm", Vector3.ZERO)
		eb.emit_signal("notification_banner", "Joined " + gname, "Guild contracts and notices are now open.", Color(0.55, 0.86, 0.62))
	return {
		"success": true,
		"already_member": false,
		"guild_id": gid_int,
		"guild_name": gname,
	}


func leave_guild(profile: RefCounted, guild_id: Terms.GuildId) -> Dictionary:
	if profile == null or guild_id == Terms.GuildId.NONE:
		return {"success": false, "reason": "invalid_guild"}
	var memberships: Array = profile.get("guild_memberships") as Array
	var gid_int: int = int(guild_id)
	if not (gid_int in memberships):
		return {"success": false, "reason": "not_a_member"}
	memberships.erase(gid_int)
	return {
		"success": true,
		"guild_id": gid_int,
		"guild_name": Terms.guild_name(guild_id),
	}


func get_contract_def(contract_id: String) -> Dictionary:
	if _contracts.has(contract_id):
		return (_contracts[contract_id] as Dictionary).duplicate(true)
	return {}


func get_available_contracts(
	guild_id: Terms.GuildId = Terms.GuildId.NONE,
	zone_id: Terms.ZoneId = Terms.ZoneId.MAIN_ZONE
) -> Array[Dictionary]:
	if zone_id != Terms.ZoneId.MAIN_ZONE:
		return []
	var list: Array[Dictionary] = []
	for key: String in _contracts.keys():
		var c: Dictionary = _contracts[key] as Dictionary
		if guild_id == Terms.GuildId.NONE or int(c.get("guild_id", 0)) == int(guild_id):
			list.append(c.duplicate(true))
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a.get("title", "")) < str(b.get("title", ""))
	)
	return list


func get_active_contract(profile: RefCounted, contract_id: String) -> Dictionary:
	if profile == null or contract_id.is_empty():
		return {}
	var active: Dictionary = profile.get("active_quests") as Dictionary
	if active.has(contract_id) and active[contract_id] is Dictionary:
		return (active[contract_id] as Dictionary).duplicate(true)
	return {}


func get_contract_completion_count(profile: RefCounted, contract_id: String) -> int:
	if profile == null or not profile.has_meta(META_CONTRACT_COMPLETIONS):
		return 0
	var counts: Variant = profile.get_meta(META_CONTRACT_COMPLETIONS)
	if counts is Dictionary:
		return int((counts as Dictionary).get(contract_id, 0))
	return 0


func accept_contract(
	profile: RefCounted,
	contract_id: String,
	zone_id: Terms.ZoneId = Terms.ZoneId.MAIN_ZONE
) -> Dictionary:
	if profile == null or not _contracts.has(contract_id):
		return {"success": false, "reason": "unknown_contract"}
	if zone_id != Terms.ZoneId.MAIN_ZONE:
		return {"success": false, "reason": "not_in_main_zone"}

	var active: Dictionary = profile.get("active_quests") as Dictionary
	if active.has(contract_id):
		return {"success": false, "reason": "already_active"}

	var cdef: Dictionary = get_contract_def(contract_id)
	var target: int = maxi(1, int(cdef.get("target", 1)))
	var entry: Dictionary = {
		"contract_id": contract_id,
		"is_guild_contract": true,
		"repeatable": true,
		"guild_id": int(cdef.get("guild_id", 0)),
		"title": str(cdef.get("title", contract_id)),
		"progress": 0,
		"target": target,
		"status": "active",
		"difficulty_assessment": str(cdef.get("difficulty_assessment", "")),
	}
	active[contract_id] = entry

	var eb: Node = _autoload("EventBus")
	if eb != null:
		eb.emit_signal("quest_updated", contract_id, "accepted", 0, target)

	return {
		"success": true,
		"reason": "accepted",
		"contract": entry.duplicate(true),
	}


func advance_contract_progress(
	profile: RefCounted,
	contract_id: String,
	amount: int = 1
) -> Dictionary:
	if profile == null or amount <= 0:
		return {"success": false, "reason": "invalid_request"}
	var active: Dictionary = profile.get("active_quests") as Dictionary
	if not active.has(contract_id):
		return {"success": false, "reason": "contract_not_active"}

	var entry: Dictionary = active[contract_id] as Dictionary
	var target: int = maxi(1, int(entry.get("target", 1)))
	var next_progress: int = clampi(int(entry.get("progress", 0)) + amount, 0, target)
	entry["progress"] = next_progress
	entry["status"] = "ready_to_turn_in" if next_progress >= target else "active"
	active[contract_id] = entry

	var eb: Node = _autoload("EventBus")
	if eb != null:
		eb.emit_signal("quest_updated", contract_id, str(entry["status"]), next_progress, target)

	return {
		"success": true,
		"progress": next_progress,
		"target": target,
		"ready_to_turn_in": next_progress >= target,
	}


func turn_in_contract(
	profile: RefCounted,
	contract_id: String,
	zone_id: Terms.ZoneId = Terms.ZoneId.MAIN_ZONE
) -> Dictionary:
	if profile == null or not _contracts.has(contract_id):
		return {"success": false, "reason": "unknown_contract"}
	if zone_id != Terms.ZoneId.MAIN_ZONE:
		return {"success": false, "reason": "not_in_main_zone"}

	var active: Dictionary = profile.get("active_quests") as Dictionary
	if not active.has(contract_id):
		return {"success": false, "reason": "contract_not_active"}

	var entry: Dictionary = active[contract_id] as Dictionary
	var progress: int = int(entry.get("progress", 0))
	var target: int = maxi(1, int(entry.get("target", 1)))
	if progress < target:
		return {
			"success": false,
			"reason": "incomplete",
			"progress": progress,
			"target": target,
		}

	var cdef: Dictionary = get_contract_def(contract_id)
	var gold_reward: int = maxi(0, int(cdef.get("reward_gold", 0)))
	var xp_reward: int = maxi(0, int(cdef.get("reward_xp", 0)))
	var mat_rewards: Dictionary = cdef.get("reward_materials", {}) as Dictionary

	if gold_reward > 0:
		profile.set("gold", int(profile.get("gold")) + gold_reward)
	var xp_summary: Dictionary = {}
	if xp_reward > 0:
		xp_summary = CharacterProgression.grant_xp(profile, xp_reward)
	for mat_key: Variant in mat_rewards.keys():
		_inv_mgr.add_material(profile, str(mat_key), int(mat_rewards[mat_key]))

	# Remove from active_quests so the repeatable contract can be accepted again
	active.erase(contract_id)

	var counts: Dictionary = {}
	if profile.has_meta(META_CONTRACT_COMPLETIONS):
		var raw_counts: Variant = profile.get_meta(META_CONTRACT_COMPLETIONS)
		if raw_counts is Dictionary:
			counts = raw_counts as Dictionary
	var total_completions: int = int(counts.get(contract_id, 0)) + 1
	counts[contract_id] = total_completions
	profile.set_meta(META_CONTRACT_COMPLETIONS, counts)

	var eb: Node = _autoload("EventBus")
	if eb != null:
		eb.emit_signal("quest_updated", contract_id, "completed", target, target)
		eb.emit_signal("sfx_requested", "chest", Vector3.ZERO)
		eb.emit_signal(
			"notification_banner",
			"Contract Completed: " + str(cdef.get("title", contract_id)),
			"+%d Gold, +%d XP" % [gold_reward, xp_reward],
			Color(0.96, 0.82, 0.36)
		)

	return {
		"success": true,
		"reason": "completed",
		"contract_id": contract_id,
		"gold_gained": gold_reward,
		"xp_gained": xp_reward,
		"xp_summary": xp_summary,
		"materials_gained": mat_rewards.duplicate(true),
		"completions_count": total_completions,
	}


func on_enemy_defeated(
	profile: RefCounted,
	is_boss: bool = false,
	zone_id: Terms.ZoneId = Terms.ZoneId.SUNLIT_MEADOW
) -> void:
	if profile == null:
		return
	var active: Dictionary = profile.get("active_quests") as Dictionary
	if active.has("adv_meadow_patrol") and zone_id == Terms.ZoneId.SUNLIT_MEADOW:
		advance_contract_progress(profile, "adv_meadow_patrol", 1)
	if is_boss and active.has("adv_briar_warden_hunt") and zone_id == Terms.ZoneId.SUNLIT_MEADOW:
		advance_contract_progress(profile, "adv_briar_warden_hunt", 1)


func on_subzone_entered(profile: RefCounted, subzone_id: Terms.SubzoneId) -> void:
	if profile == null:
		return
	var active: Dictionary = profile.get("active_quests") as Dictionary
	if subzone_id == Terms.SubzoneId.CARAVAN_CAMP and active.has("merch_caravan_tally"):
		advance_contract_progress(profile, "merch_caravan_tally", 1)
