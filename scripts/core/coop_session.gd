extends Node
## Cooperative session and character roster manager supporting Local Couch Play
## and Network Play readiness (up to 4 players, personal loot/discoveries,
## Main-Zone-only party joining, any-time leaving, no friendly fire default).


class PlayerProfile extends RefCounted:
	var player_id: int = 0
	var peer_id: int = 1
	var local_slot: int = 0
	var is_local: bool = true
	var display_name: String = "Adventurer"
	var species: Terms.SpeciesId = Terms.SpeciesId.FOX
	var accent_color: Color = Color(0.95, 0.52, 0.24)
	var weapon_id: String = "ember_blade"
	var carried_weapons: Array[String] = []
	var active_ability_ids: Array[String] = []
	var passive_ability_ids: Array[String] = []
	var ability_library: Array[String] = []
	var level: int = 1
	var xp: int = 0
	var gold: int = 25
	var max_hp: float = 100.0
	var hp: float = 100.0
	var max_stamina: float = 100.0
	var stamina: float = 100.0
	var max_mana: float = 60.0
	var mana: float = 60.0
	var potion_charges: int = 3
	var max_potion_charges: int = 3
	var is_downed: bool = false
	var current_zone: Terms.ZoneId = Terms.ZoneId.MAIN_ZONE
	var current_subzone: Terms.SubzoneId = Terms.SubzoneId.SUNLIT_PLAZA
	var discovered_zones: Array[Terms.ZoneId] = []
	var discovered_subzones: Array[Terms.SubzoneId] = []
	var discovered_fast_travel: Array[String] = []
	var inventory: Array[Dictionary] = []
	var materials_inventory: Dictionary = {}
	var attributes: Dictionary = {}

	func _init() -> void:
		attributes = create_default_attributes()

	static func create_default_attributes() -> Dictionary:
		var attrs: Dictionary = {}
		for key: String in Terms.ATTRIBUTE_KEYS:
			attrs[key] = 0
		return attrs

	func get_attribute(attr_key: String) -> float:
		if attributes.has(attr_key):
			return float(attributes[attr_key])
		return 0.0

	func get_effective_max_hp() -> float:
		return max_hp + get_attribute("health") * 10.0

	func get_effective_max_stamina() -> float:
		return max_stamina + get_attribute("stamina") * 8.0

	func get_effective_max_mana() -> float:
		return max_mana + get_attribute("mana") * 8.0

	func to_dict() -> Dictionary:
		var zone_ints: Array[int] = []
		for z: Terms.ZoneId in discovered_zones:
			zone_ints.append(int(z))
		var subzone_ints: Array[int] = []
		for sz: Terms.SubzoneId in discovered_subzones:
			subzone_ints.append(int(sz))
		return {
			"player_id": player_id,
			"peer_id": peer_id,
			"local_slot": local_slot,
			"is_local": is_local,
			"display_name": display_name,
			"species": int(species),
			"accent_color": accent_color.to_html(),
			"weapon_id": weapon_id,
			"carried_weapons": carried_weapons.duplicate(),
			"active_ability_ids": active_ability_ids.duplicate(),
			"passive_ability_ids": passive_ability_ids.duplicate(),
			"ability_library": ability_library.duplicate(),
			"level": level,
			"xp": xp,
			"gold": gold,
			"max_hp": max_hp,
			"hp": hp,
			"max_stamina": max_stamina,
			"stamina": stamina,
			"max_mana": max_mana,
			"mana": mana,
			"potion_charges": potion_charges,
			"max_potion_charges": max_potion_charges,
			"is_downed": is_downed,
			"current_zone": int(current_zone),
			"current_subzone": int(current_subzone),
			"discovered_zones": zone_ints,
			"discovered_subzones": subzone_ints,
			"discovered_fast_travel": discovered_fast_travel.duplicate(),
			"inventory": inventory.duplicate(true),
			"materials_inventory": materials_inventory.duplicate(true),
			"attributes": attributes.duplicate(true),
		}

	static func from_dict(data: Dictionary) -> PlayerProfile:
		var p: PlayerProfile = PlayerProfile.new()
		p.player_id = int(data.get("player_id", 0))
		p.peer_id = int(data.get("peer_id", 1))
		p.local_slot = int(data.get("local_slot", 0))
		p.is_local = bool(data.get("is_local", true))
		p.display_name = str(data.get("display_name", "Adventurer"))
		p.species = int(data.get("species", int(Terms.SpeciesId.FOX))) as Terms.SpeciesId
		p.accent_color = Color.from_string(str(data.get("accent_color", "f2853d")), Color.ORANGE)
		p.weapon_id = str(data.get("weapon_id", "ember_blade"))

		p.carried_weapons.clear()
		for w_val: Variant in data.get("carried_weapons", []):
			p.carried_weapons.append(str(w_val))

		p.active_ability_ids.clear()
		for a_val: Variant in data.get("active_ability_ids", []):
			p.active_ability_ids.append(str(a_val))

		p.passive_ability_ids.clear()
		for pa_val: Variant in data.get("passive_ability_ids", []):
			p.passive_ability_ids.append(str(pa_val))

		p.ability_library.clear()
		for lib_val: Variant in data.get("ability_library", []):
			p.ability_library.append(str(lib_val))

		p.level = int(data.get("level", 1))
		p.xp = int(data.get("xp", 0))
		p.gold = int(data.get("gold", 25))
		p.max_hp = float(data.get("max_hp", 100.0))
		p.hp = float(data.get("hp", p.max_hp))
		p.max_stamina = float(data.get("max_stamina", 100.0))
		p.stamina = float(data.get("stamina", p.max_stamina))
		p.max_mana = float(data.get("max_mana", 60.0))
		p.mana = float(data.get("mana", p.max_mana))
		p.potion_charges = int(data.get("potion_charges", 3))
		p.max_potion_charges = int(data.get("max_potion_charges", 3))
		p.is_downed = bool(data.get("is_downed", false))
		p.current_zone = int(data.get("current_zone", int(Terms.ZoneId.MAIN_ZONE))) as Terms.ZoneId
		p.current_subzone = int(data.get("current_subzone", int(Terms.SubzoneId.NONE))) as Terms.SubzoneId

		p.discovered_zones.clear()
		for z_val: Variant in data.get("discovered_zones", []):
			p.discovered_zones.append(int(z_val) as Terms.ZoneId)

		p.discovered_subzones.clear()
		for sz_val: Variant in data.get("discovered_subzones", []):
			p.discovered_subzones.append(int(sz_val) as Terms.SubzoneId)

		p.discovered_fast_travel.clear()
		for ft_val: Variant in data.get("discovered_fast_travel", []):
			p.discovered_fast_travel.append(str(ft_val))

		var raw_inv: Array = data.get("inventory", []) as Array
		p.inventory.clear()
		for item: Variant in raw_inv:
			if item is Dictionary:
				p.inventory.append((item as Dictionary).duplicate(true))

		var raw_mats: Dictionary = data.get("materials_inventory", {}) as Dictionary
		p.materials_inventory = raw_mats.duplicate(true)

		var raw_attrs: Dictionary = data.get("attributes", {}) as Dictionary
		p.attributes = create_default_attributes()
		for k: Variant in raw_attrs.keys():
			p.attributes[str(k)] = raw_attrs[k]
		return p


var players: Array[PlayerProfile] = []
var max_players: int = 4
var host_peer_id: int = 1


func _ready() -> void:
	reset_default_couch_session()


func reset_default_couch_session() -> void:
	players.clear()

	# Player 1: Pip (Fox, Ember Blade / Oak Sword, Flame Arc + Whirl Dash)
	var pip: PlayerProfile = PlayerProfile.new()
	pip.player_id = 0
	pip.peer_id = 1
	pip.local_slot = 0
	pip.is_local = true
	pip.display_name = "Pip"
	pip.species = Terms.SpeciesId.FOX
	pip.accent_color = Color(0.95, 0.52, 0.24)
	pip.weapon_id = "ember_blade"
	pip.carried_weapons = ["ember_blade", "oak_sword"]
	pip.active_ability_ids = ["flame_arc", "whirl_dash"]
	pip.ability_library = ["flame_arc", "whirl_dash"]
	pip.attributes["strength"] = 3
	pip.attributes["fire"] = 4
	pip.attributes["wind"] = 2
	pip.attributes["stamina"] = 1
	pip.current_zone = Terms.ZoneId.MAIN_ZONE
	pip.current_subzone = Terms.SubzoneId.SUNLIT_PLAZA
	pip.discovered_zones = [Terms.ZoneId.MAIN_ZONE]
	pip.discovered_subzones = [Terms.SubzoneId.SUNLIT_PLAZA]
	pip.discovered_fast_travel = ["main_zone_gate"]
	players.append(pip)

	# Player 2: Clover (Cat, Gale Staff / Hunter's Bow, Gale Gust + Mending Bloom)
	var clover: PlayerProfile = PlayerProfile.new()
	clover.player_id = 1
	clover.peer_id = 1
	clover.local_slot = 1
	clover.is_local = true
	clover.display_name = "Clover"
	clover.species = Terms.SpeciesId.CAT
	clover.accent_color = Color(0.38, 0.78, 0.72)
	clover.weapon_id = "gale_staff"
	clover.carried_weapons = ["gale_staff", "hunters_bow"]
	clover.active_ability_ids = ["gale_gust", "mending_bloom"]
	clover.ability_library = ["gale_gust", "mending_bloom"]
	clover.attributes["wind"] = 4
	clover.attributes["water"] = 2
	clover.attributes["mana"] = 3
	clover.attributes["critical_chance"] = 1
	clover.current_zone = Terms.ZoneId.MAIN_ZONE
	clover.current_subzone = Terms.SubzoneId.SUNLIT_PLAZA
	clover.discovered_zones = [Terms.ZoneId.MAIN_ZONE]
	clover.discovered_subzones = [Terms.SubzoneId.SUNLIT_PLAZA]
	clover.discovered_fast_travel = ["main_zone_gate"]
	players.append(clover)
	revive_all_players()


func can_join_party(zone: Terms.ZoneId) -> bool:
	return zone == Terms.ZoneId.MAIN_ZONE and players.size() < max_players


func join_party(profile: PlayerProfile, party_zone: Terms.ZoneId = Terms.ZoneId.MAIN_ZONE) -> bool:
	if profile == null:
		return false
	if not can_join_party(party_zone):
		return false
	for existing: PlayerProfile in players:
		if existing.player_id == profile.player_id:
			return false
	players.append(profile)
	return true


func leave_party(player_id: int) -> bool:
	for i: int in range(players.size()):
		if players[i].player_id == player_id:
			players.remove_at(i)
			return true
	return false


func is_authoritative() -> bool:
	var mp: MultiplayerAPI = get_tree().get_multiplayer() if is_inside_tree() else null
	if mp == null or mp.multiplayer_peer == null:
		return true
	return mp.is_server()


func get_player(player_id: int) -> PlayerProfile:
	for p: PlayerProfile in players:
		if p.player_id == player_id:
			return p
	return null


func get_all_players() -> Array[PlayerProfile]:
	return players.duplicate()


func get_local_players() -> Array[PlayerProfile]:
	var local_list: Array[PlayerProfile] = []
	for p: PlayerProfile in players:
		if p.is_local:
			local_list.append(p)
	return local_list


func get_player_count() -> int:
	return players.size()


func all_players_downed() -> bool:
	if players.is_empty():
		return false
	for p: PlayerProfile in players:
		if not p.is_downed:
			return false
	return true


func record_personal_discovery(
	player_id: int,
	zone_id: Terms.ZoneId,
	subzone_id: Terms.SubzoneId = Terms.SubzoneId.NONE,
	fast_travel_id: String = ""
) -> void:
	var profile: PlayerProfile = get_player(player_id)
	if profile == null:
		return
	if not (zone_id in profile.discovered_zones):
		profile.discovered_zones.append(zone_id)
	if subzone_id != Terms.SubzoneId.NONE and not (subzone_id in profile.discovered_subzones):
		profile.discovered_subzones.append(subzone_id)
	if not fast_travel_id.is_empty() and not (fast_travel_id in profile.discovered_fast_travel):
		profile.discovered_fast_travel.append(fast_travel_id)
		var ft_point: WorldState.FastTravelPointDef = WorldState.get_fast_travel_point(fast_travel_id)
		var ft_name: String = ft_point.display_name if ft_point != null else fast_travel_id
		EventBus.fast_travel_unlocked.emit(player_id, fast_travel_id, ft_name)


func set_player_zone(player_id: int, zone_id: Terms.ZoneId, subzone_id: Terms.SubzoneId = Terms.SubzoneId.NONE) -> void:
	var profile: PlayerProfile = get_player(player_id)
	if profile == null:
		return
	var changed: bool = (profile.current_zone != zone_id) or (profile.current_subzone != subzone_id)
	profile.current_zone = zone_id
	profile.current_subzone = subzone_id
	record_personal_discovery(player_id, zone_id, subzone_id)
	if changed:
		EventBus.player_zone_changed.emit(player_id, zone_id, subzone_id)


func award_personal_loot(player_id: int, item_data: Dictionary) -> bool:
	var profile: PlayerProfile = get_player(player_id)
	if profile == null:
		return false
	var gold_amount: int = int(item_data.get("gold", 0))
	var xp_amount: int = int(item_data.get("xp", 0))
	if gold_amount > 0:
		profile.gold += gold_amount
	if xp_amount > 0:
		profile.xp += xp_amount
	var item_type: String = str(item_data.get("type", "gear"))
	if item_type == "material":
		var mat_id: String = str(item_data.get("id", "herb"))
		var count: int = int(item_data.get("count", 1))
		var prev_count: int = int(profile.materials_inventory.get(mat_id, 0))
		profile.materials_inventory[mat_id] = prev_count + count
	elif item_type == "weapon":
		var w_id: String = str(item_data.get("id", ""))
		if not w_id.is_empty() and not (w_id in profile.carried_weapons):
			profile.carried_weapons.append(w_id)
	elif item_type != "currency":
		profile.inventory.append(item_data.duplicate(true))
	EventBus.loot_picked_up.emit(player_id, item_data)
	return true


func switch_player_weapon(player_id: int) -> String:
	var profile: PlayerProfile = get_player(player_id)
	if profile == null or profile.carried_weapons.is_empty():
		return ""
	var idx: int = profile.carried_weapons.find(profile.weapon_id)
	var next_idx: int = (idx + 1) % profile.carried_weapons.size()
	profile.weapon_id = profile.carried_weapons[next_idx]
	return profile.weapon_id


func revive_all_players() -> void:
	for p: PlayerProfile in players:
		p.is_downed = false
		p.hp = p.get_effective_max_hp()
		p.stamina = p.get_effective_max_stamina()
		p.mana = p.get_effective_max_mana()
