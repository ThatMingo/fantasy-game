extends Node
## Cooperative session, character roster, and shared account state manager
## supporting 1-4 Local Couch Play and Network Play readiness, 5 character slots,
## 10-slot shared Bank, unlocked species, and Stitching Shop appearance catalog.

const MAX_CHARACTER_SLOTS: int = 5
const MAX_BANK_SLOTS: int = 10


class PlayerProfile extends RefCounted:
	var player_id: int = 0
	var peer_id: int = 1
	var local_slot: int = 0
	var is_local: bool = true
	var character_slot: int = 0
	var is_guest: bool = false
	var guest_slot: int = -1
	var display_name: String = "Adventurer"
	var species: Terms.SpeciesId = Terms.SpeciesId.FOX
	var accent_color: Color = Color(0.95, 0.52, 0.24)
	var weapon_id: String = "ember_blade"
	var carried_weapons: Array[String] = []
	var active_ability_ids: Array[String] = []
	var passive_ability_ids: Array[String] = []
	var ability_library: Array[String] = []
	var ability_levels: Dictionary = {}
	var level: int = 1
	var xp: int = 0
	var unspent_stat_points: int = 0
	var reroll_tokens: int = 0
	var gold: int = 25
	var max_hp: float = 100.0
	var hp: float = 100.0
	var max_stamina: float = 100.0
	var stamina: float = 100.0
	var max_mana: float = 60.0
	var mana: float = 60.0
	var health_regen_per_sec: float = 1.5
	var potion_charges: int = 3
	var max_potion_charges: int = 3
	var is_downed: bool = false
	var is_in_pvp_arena: bool = false
	var is_in_training_grounds: bool = false
	var current_zone: Terms.ZoneId = Terms.ZoneId.MAIN_ZONE
	var current_subzone: Terms.SubzoneId = Terms.SubzoneId.SUNLIT_PLAZA
	var discovered_zones: Array[Terms.ZoneId] = []
	var discovered_subzones: Array[Terms.SubzoneId] = []
	var discovered_fast_travel: Array[String] = []
	var discovered_secrets: Array[String] = []
	var inventory: Array[Dictionary] = []
	var materials_inventory: Dictionary = {}
	var equipped_gear: Dictionary = {}
	var learned_recipes: Array[String] = []
	var owned_homes: Array[String] = []
	var personal_storage: Array[Dictionary] = []
	var completed_quests: Array[String] = []
	var active_quests: Dictionary = {}
	var guild_memberships: Array[int] = []
	var attributes: Dictionary = {}
	# Guest-only personal unlocks (Guests share nothing with Player account)
	var personal_unlocked_species: Array[Terms.SpeciesId] = []
	var personal_stitching_catalog: Dictionary = {}

	func _init() -> void:
		attributes = create_default_attributes()
		personal_unlocked_species = create_starter_species_list()

	static func create_starter_species_list() -> Array[Terms.SpeciesId]:
		return [
			Terms.SpeciesId.FOX,
			Terms.SpeciesId.BEAR,
			Terms.SpeciesId.CAT,
			Terms.SpeciesId.RABBIT,
			Terms.SpeciesId.BADGER,
			Terms.SpeciesId.OWL,
			Terms.SpeciesId.BOAR,
			Terms.SpeciesId.STAG,
		]

	static func create_default_attributes() -> Dictionary:
		var attrs: Dictionary = {}
		for key: String in Terms.ATTRIBUTE_KEYS:
			attrs[key] = 0
		return attrs

	func get_attribute(attr_key: String) -> float:
		if attributes.has(attr_key):
			return float(attributes[attr_key])
		return 0.0

	func get_ability_level(ability_id: String) -> int:
		return maxi(1, int(ability_levels.get(ability_id, 1)))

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
		var personal_sp_ints: Array[int] = []
		for sp: Terms.SpeciesId in personal_unlocked_species:
			personal_sp_ints.append(int(sp))
		return {
			"player_id": player_id,
			"peer_id": peer_id,
			"local_slot": local_slot,
			"is_local": is_local,
			"character_slot": character_slot,
			"is_guest": is_guest,
			"guest_slot": guest_slot,
			"display_name": display_name,
			"species": int(species),
			"accent_color": accent_color.to_html(),
			"weapon_id": weapon_id,
			"carried_weapons": carried_weapons.duplicate(),
			"active_ability_ids": active_ability_ids.duplicate(),
			"passive_ability_ids": passive_ability_ids.duplicate(),
			"ability_library": ability_library.duplicate(),
			"ability_levels": ability_levels.duplicate(true),
			"level": level,
			"xp": xp,
			"unspent_stat_points": unspent_stat_points,
			"reroll_tokens": reroll_tokens,
			"gold": gold,
			"max_hp": max_hp,
			"hp": hp,
			"max_stamina": max_stamina,
			"stamina": stamina,
			"max_mana": max_mana,
			"mana": mana,
			"health_regen_per_sec": health_regen_per_sec,
			"potion_charges": potion_charges,
			"max_potion_charges": max_potion_charges,
			"is_downed": is_downed,
			"is_in_pvp_arena": is_in_pvp_arena,
			"is_in_training_grounds": is_in_training_grounds,
			"current_zone": int(current_zone),
			"current_subzone": int(current_subzone),
			"discovered_zones": zone_ints,
			"discovered_subzones": subzone_ints,
			"discovered_fast_travel": discovered_fast_travel.duplicate(),
			"discovered_secrets": discovered_secrets.duplicate(),
			"inventory": inventory.duplicate(true),
			"materials_inventory": materials_inventory.duplicate(true),
			"equipped_gear": equipped_gear.duplicate(true),
			"learned_recipes": learned_recipes.duplicate(),
			"owned_homes": owned_homes.duplicate(),
			"personal_storage": personal_storage.duplicate(true),
			"completed_quests": completed_quests.duplicate(),
			"active_quests": active_quests.duplicate(true),
			"guild_memberships": guild_memberships.duplicate(),
			"attributes": attributes.duplicate(true),
			"personal_unlocked_species": personal_sp_ints,
			"personal_stitching_catalog": personal_stitching_catalog.duplicate(true),
		}

	static func from_dict(data: Dictionary) -> PlayerProfile:
		var p: PlayerProfile = PlayerProfile.new()
		p.player_id = int(data.get("player_id", 0))
		p.peer_id = int(data.get("peer_id", 1))
		p.local_slot = int(data.get("local_slot", 0))
		p.is_local = bool(data.get("is_local", true))
		p.character_slot = clampi(int(data.get("character_slot", 0)), 0, MAX_CHARACTER_SLOTS - 1)
		p.is_guest = bool(data.get("is_guest", false))
		p.guest_slot = int(data.get("guest_slot", -1))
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

		p.ability_levels.clear()
		var raw_ab_lvls: Dictionary = data.get("ability_levels", {}) as Dictionary
		for ab_key: Variant in raw_ab_lvls.keys():
			p.ability_levels[str(ab_key)] = int(raw_ab_lvls[ab_key])

		p.level = int(data.get("level", 1))
		p.xp = int(data.get("xp", 0))
		p.unspent_stat_points = int(data.get("unspent_stat_points", 0))
		p.reroll_tokens = int(data.get("reroll_tokens", 0))
		p.gold = int(data.get("gold", 25))
		p.max_hp = float(data.get("max_hp", 100.0))
		p.hp = float(data.get("hp", p.max_hp))
		p.max_stamina = float(data.get("max_stamina", 100.0))
		p.stamina = float(data.get("stamina", p.max_stamina))
		p.max_mana = float(data.get("max_mana", 60.0))
		p.mana = float(data.get("mana", p.max_mana))
		p.health_regen_per_sec = float(data.get("health_regen_per_sec", 1.5))
		p.potion_charges = int(data.get("potion_charges", 3))
		p.max_potion_charges = int(data.get("max_potion_charges", 3))
		p.is_downed = bool(data.get("is_downed", false))
		p.is_in_pvp_arena = bool(data.get("is_in_pvp_arena", false))
		p.is_in_training_grounds = bool(data.get("is_in_training_grounds", false))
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

		p.discovered_secrets.clear()
		for sec_val: Variant in data.get("discovered_secrets", []):
			p.discovered_secrets.append(str(sec_val))

		var raw_inv: Array = data.get("inventory", []) as Array
		p.inventory.clear()
		for item: Variant in raw_inv:
			if item is Dictionary:
				p.inventory.append((item as Dictionary).duplicate(true))

		var raw_mats: Dictionary = data.get("materials_inventory", {}) as Dictionary
		p.materials_inventory = raw_mats.duplicate(true)

		var raw_gear: Dictionary = data.get("equipped_gear", {}) as Dictionary
		p.equipped_gear = raw_gear.duplicate(true)

		p.learned_recipes.clear()
		for rec_val: Variant in data.get("learned_recipes", []):
			p.learned_recipes.append(str(rec_val))

		p.owned_homes.clear()
		for home_val: Variant in data.get("owned_homes", []):
			p.owned_homes.append(str(home_val))

		var raw_storage: Array = data.get("personal_storage", []) as Array
		p.personal_storage.clear()
		for st_item: Variant in raw_storage:
			if st_item is Dictionary:
				p.personal_storage.append((st_item as Dictionary).duplicate(true))

		p.completed_quests.clear()
		for q_val: Variant in data.get("completed_quests", []):
			p.completed_quests.append(str(q_val))

		var raw_active_quests: Dictionary = data.get("active_quests", {}) as Dictionary
		p.active_quests = raw_active_quests.duplicate(true)

		p.guild_memberships.clear()
		for g_val: Variant in data.get("guild_memberships", []):
			p.guild_memberships.append(int(g_val))

		var raw_attrs: Dictionary = data.get("attributes", {}) as Dictionary
		p.attributes = create_default_attributes()
		for k: Variant in raw_attrs.keys():
			p.attributes[str(k)] = raw_attrs[k]

		p.personal_unlocked_species.clear()
		var raw_psp: Variant = data.get("personal_unlocked_species", [])
		if raw_psp is Array:
			for psp_val: Variant in (raw_psp as Array):
				var sp_id: Terms.SpeciesId = int(psp_val) as Terms.SpeciesId
				if not (sp_id in p.personal_unlocked_species):
					p.personal_unlocked_species.append(sp_id)
		if p.personal_unlocked_species.is_empty():
			p.personal_unlocked_species = create_starter_species_list()

		var raw_pcat: Variant = data.get("personal_stitching_catalog", {})
		if raw_pcat is Dictionary:
			p.personal_stitching_catalog = (raw_pcat as Dictionary).duplicate(true)
		else:
			p.personal_stitching_catalog = {}
		return p


var players: Array[PlayerProfile] = []
var max_players: int = 4
var host_peer_id: int = 1

# Account-wide shared progression (shared across Player's 5 character slots; NOT Guests)
var shared_bank: Array[Dictionary] = []
var unlocked_species: Array[Terms.SpeciesId] = []
var stitching_catalog: Dictionary = {}
var last_played_slot: int = -1
var has_created_first_character: bool = false


func _ready() -> void:
	reset_default_couch_session()


static func create_profile_instance() -> PlayerProfile:
	return PlayerProfile.new()


static func deserialize_profile_dict(data: Dictionary) -> PlayerProfile:
	return PlayerProfile.from_dict(data)


func _ensure_starter_species() -> void:
	var starters: Array[Terms.SpeciesId] = [
		Terms.SpeciesId.FOX,
		Terms.SpeciesId.BEAR,
		Terms.SpeciesId.CAT,
		Terms.SpeciesId.RABBIT,
		Terms.SpeciesId.BADGER,
		Terms.SpeciesId.OWL,
		Terms.SpeciesId.BOAR,
		Terms.SpeciesId.STAG,
	]
	for sp: Terms.SpeciesId in starters:
		if not (sp in unlocked_species):
			unlocked_species.append(sp)


func _build_preset_player(slot: int) -> PlayerProfile:
	var p: PlayerProfile = PlayerProfile.new()
	p.player_id = slot
	p.peer_id = 1
	p.local_slot = slot
	p.is_local = true
	p.character_slot = slot
	p.current_zone = Terms.ZoneId.MAIN_ZONE
	p.current_subzone = Terms.SubzoneId.SUNLIT_PLAZA
	p.discovered_zones = [Terms.ZoneId.MAIN_ZONE]
	p.discovered_subzones = [Terms.SubzoneId.SUNLIT_PLAZA]
	p.discovered_fast_travel = ["main_zone_gate"]

	match slot:
		0:
			# Player 1: Pip (Fox, Ember Blade / Oak Sword, Flame Arc + Whirl Dash)
			p.display_name = "Pip"
			p.species = Terms.SpeciesId.FOX
			p.accent_color = Color(0.95, 0.52, 0.24)
			p.weapon_id = "ember_blade"
			p.carried_weapons = ["ember_blade", "oak_sword"]
			p.active_ability_ids = ["flame_arc", "whirl_dash"]
			p.ability_library = ["flame_arc", "whirl_dash"]
			p.ability_levels = {"flame_arc": 1, "whirl_dash": 1}
			p.attributes["strength"] = 3
			p.attributes["fire"] = 4
			p.attributes["wind"] = 2
			p.attributes["stamina"] = 1
		1:
			# Player 2: Clover (Cat, Gale Staff / Hunter's Bow, Gale Gust + Mending Bloom)
			p.display_name = "Clover"
			p.species = Terms.SpeciesId.CAT
			p.accent_color = Color(0.38, 0.78, 0.72)
			p.weapon_id = "gale_staff"
			p.carried_weapons = ["gale_staff", "hunters_bow"]
			p.active_ability_ids = ["gale_gust", "mending_bloom"]
			p.ability_library = ["gale_gust", "mending_bloom"]
			p.ability_levels = {"gale_gust": 1, "mending_bloom": 1}
			p.attributes["wind"] = 4
			p.attributes["water"] = 2
			p.attributes["mana"] = 3
			p.attributes["critical_chance"] = 1
		2:
			# Player 3: Bramble (Badger, Iron Greatsword / Sun Spear, Stone Slam + Flame Arc)
			p.display_name = "Bramble"
			p.species = Terms.SpeciesId.BADGER
			p.accent_color = Color(0.76, 0.58, 0.34)
			p.weapon_id = "iron_greatsword"
			p.carried_weapons = ["iron_greatsword", "sun_spear"]
			p.active_ability_ids = ["stone_slam", "flame_arc"]
			p.ability_library = ["stone_slam", "flame_arc"]
			p.ability_levels = {"stone_slam": 1, "flame_arc": 1}
			p.attributes["strength"] = 4
			p.attributes["defense"] = 3
			p.attributes["health"] = 2
			p.attributes["earth"] = 1
		3:
			# Player 4: Willow (Owl, Tide Wand / Frost Longbow, Frost Lance + Spark Bolt)
			p.display_name = "Willow"
			p.species = Terms.SpeciesId.OWL
			p.accent_color = Color(0.56, 0.78, 0.96)
			p.weapon_id = "tide_wand"
			p.carried_weapons = ["tide_wand", "frost_longbow"]
			p.active_ability_ids = ["frost_lance", "spark_bolt"]
			p.ability_library = ["frost_lance", "spark_bolt"]
			p.ability_levels = {"frost_lance": 1, "spark_bolt": 1}
			p.attributes["ice"] = 3
			p.attributes["lightning"] = 3
			p.attributes["mana"] = 2
			p.attributes["critical_damage"] = 2
	return p


func reset_default_couch_session() -> void:
	players.clear()
	_ensure_starter_species()
	players.append(_build_preset_player(0))
	players.append(_build_preset_player(1))
	revive_all_players()


func set_couch_player_count(count: int) -> void:
	var target_count: int = clampi(count, 1, max_players)
	players.clear()
	_ensure_starter_species()
	for slot: int in range(target_count):
		players.append(_build_preset_player(slot))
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


func set_single_player_session(profile: PlayerProfile) -> void:
	if profile == null:
		return
	players.clear()
	_ensure_starter_species()
	profile.player_id = 0
	profile.peer_id = host_peer_id
	profile.local_slot = 0
	profile.is_local = true
	if profile.hp <= 0.0 or profile.is_downed:
		profile.is_downed = false
		profile.hp = profile.get_effective_max_hp()
		profile.stamina = profile.get_effective_max_stamina()
		profile.mana = profile.get_effective_max_mana()
	players.append(profile)
	if not profile.is_guest:
		last_played_slot = profile.character_slot
		has_created_first_character = true


func get_next_available_player_id() -> int:
	for candidate: int in range(max_players + 4):
		if get_player(candidate) == null:
			return candidate
	return players.size()


func reindex_local_slots() -> void:
	var slot_idx: int = 0
	for p: PlayerProfile in players:
		if p.is_local:
			p.local_slot = slot_idx
			slot_idx += 1


func leave_party(player_id: int) -> bool:
	for i: int in range(players.size()):
		if players[i].player_id == player_id:
			players.remove_at(i)
			reindex_local_slots()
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
		_grant_xp_via_progression(profile, xp_amount)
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


func _grant_xp_via_progression(profile: PlayerProfile, xp_amount: int) -> void:
	if profile == null or xp_amount <= 0:
		return
	if ResourceLoader.exists("res://scripts/progression/character_progression.gd"):
		var prog_script: GDScript = load("res://scripts/progression/character_progression.gd") as GDScript
		if prog_script != null:
			prog_script.call("grant_xp", profile, xp_amount)
			return
	profile.xp += xp_amount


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


func deposit_to_bank(item_data: Dictionary) -> bool:
	if shared_bank.size() >= MAX_BANK_SLOTS:
		return false
	shared_bank.append(item_data.duplicate(true))
	return true


func withdraw_from_bank(slot_index: int) -> Dictionary:
	if slot_index < 0 or slot_index >= shared_bank.size():
		return {}
	var item: Dictionary = shared_bank[slot_index].duplicate(true)
	shared_bank.remove_at(slot_index)
	return item


func unlock_stitching_appearance(appearance_id: String, entry_data: Dictionary = {}) -> void:
	if appearance_id.is_empty():
		return
	var entry: Dictionary = entry_data.duplicate(true)
	entry["id"] = appearance_id
	stitching_catalog[appearance_id] = entry


func has_stitching_appearance(appearance_id: String) -> bool:
	return stitching_catalog.has(appearance_id)


func unlock_stitching_appearance_for_profile(profile: PlayerProfile, appearance_id: String, entry_data: Dictionary = {}) -> void:
	if appearance_id.is_empty():
		return
	var entry: Dictionary = entry_data.duplicate(true)
	entry["id"] = appearance_id
	if profile != null and profile.is_guest:
		profile.personal_stitching_catalog[appearance_id] = entry
		return
	unlock_stitching_appearance(appearance_id, entry)


func has_stitching_appearance_for_profile(profile: PlayerProfile, appearance_id: String) -> bool:
	if appearance_id.is_empty():
		return false
	if profile != null and profile.is_guest:
		return profile.personal_stitching_catalog.has(appearance_id)
	return has_stitching_appearance(appearance_id)


func get_stitching_catalog_for_profile(profile: PlayerProfile) -> Dictionary:
	if profile != null and profile.is_guest:
		return profile.personal_stitching_catalog
	return stitching_catalog


func unlock_species(species_id: Terms.SpeciesId) -> void:
	if not (species_id in unlocked_species):
		unlocked_species.append(species_id)


func is_species_unlocked(species_id: Terms.SpeciesId) -> bool:
	return species_id in unlocked_species


func unlock_species_for_profile(profile: PlayerProfile, species_id: Terms.SpeciesId) -> void:
	if profile != null and profile.is_guest:
		if not (species_id in profile.personal_unlocked_species):
			profile.personal_unlocked_species.append(species_id)
		return
	unlock_species(species_id)


func is_species_unlocked_for_profile(profile: PlayerProfile, species_id: Terms.SpeciesId) -> bool:
	if profile != null and profile.is_guest:
		return species_id in profile.personal_unlocked_species
	return is_species_unlocked(species_id)


func get_unlocked_species_for_profile(profile: PlayerProfile) -> Array[Terms.SpeciesId]:
	if profile != null and profile.is_guest:
		if profile.personal_unlocked_species.is_empty():
			profile.personal_unlocked_species = PlayerProfile.create_starter_species_list()
		return profile.personal_unlocked_species.duplicate()
	_ensure_starter_species()
	return unlocked_species.duplicate()


func account_to_dict() -> Dictionary:
	var species_ints: Array[int] = []
	for sp: Terms.SpeciesId in unlocked_species:
		species_ints.append(int(sp))
	return {
		"shared_bank": shared_bank.duplicate(true),
		"unlocked_species": species_ints,
		"stitching_catalog": stitching_catalog.duplicate(true),
		"last_played_slot": last_played_slot,
		"has_created_first_character": has_created_first_character,
	}


func account_from_dict(data: Dictionary) -> void:
	shared_bank.clear()
	var raw_bank: Array = data.get("shared_bank", []) as Array
	for item: Variant in raw_bank:
		if item is Dictionary and shared_bank.size() < MAX_BANK_SLOTS:
			shared_bank.append((item as Dictionary).duplicate(true))

	unlocked_species.clear()
	for sp_val: Variant in data.get("unlocked_species", []):
		unlocked_species.append(int(sp_val) as Terms.SpeciesId)
	_ensure_starter_species()

	var raw_catalog: Dictionary = data.get("stitching_catalog", {}) as Dictionary
	stitching_catalog = raw_catalog.duplicate(true)
	last_played_slot = int(data.get("last_played_slot", -1))
	has_created_first_character = bool(data.get("has_created_first_character", false))
