class_name HousingSystem
extends RefCounted
## Main Zone Housing System implementing design/housing.md:
## - Permanent unsellable Starting Home (starting_inn_room, indoor only)
## - Tiered purchasable Homes (Cottage, Townhouse, Manor) with gardens
## - Preview/visit before buying, owning multiple homes, manual furniture removal before selling
## - Interior & outdoor customization (wall/floor/lighting don't count toward placement limit)
## - Interactive collectibles & coordinated furniture sets
## - Character-shared Personal Storage (shared across all homes of same character, separate from Bank)
## - Instanced Multiplayer Housing (multiple players can own the same physical plot_id simultaneously)

const STARTING_HOME_ID: String = "starting_inn_room"
const META_HOUSING_STATES: String = "housing_states"

const WALL_STYLES: Array[String] = [
	"warm_plaster",
	"stone_hearth",
	"oak_paneling",
	"sunlit_stucco",
	"sage_wainscot",
]

const FLOOR_STYLES: Array[String] = [
	"pine_planks",
	"herringbone_oak",
	"canal_slate",
	"terracotta_tile",
	"moss_flagstone",
]

const LIGHTING_STYLES: Array[String] = [
	"hearth_amber",
	"sunlit_daylight",
	"lantern_warmth",
	"twilight_soft",
]

static var _placed_uid_seq: int = 0

var _plots: Dictionary = {}
var _furnishing_catalog: Dictionary = {}
var _inv_mgr: InventoryManager = InventoryManager.new()


func _init(inv_mgr: InventoryManager = null) -> void:
	if inv_mgr != null:
		_inv_mgr = inv_mgr
	_build_plot_catalog()
	_build_furnishing_catalog()


static func _autoload(node_name: String) -> Node:
	return InventoryManager._autoload(node_name)


static func _next_placed_uid() -> String:
	_placed_uid_seq += 1
	return "placed_%d_%d" % [Time.get_ticks_usec(), _placed_uid_seq]


func _build_plot_catalog() -> void:
	_plots.clear()
	_plots[STARTING_HOME_ID] = {
		"plot_id": STARTING_HOME_ID,
		"display_name": "Hearthstone Inn Room",
		"tier": Terms.HomeTier.STARTING_INN_ROOM,
		"tier_name": Terms.home_tier_name(Terms.HomeTier.STARTING_INN_ROOM),
		"price": 0,
		"sell_value": 0,
		"placement_limit": 12,
		"has_garden": false,
		"garden_size": "none",
		"is_starting_home": true,
		"world_position": Vector3(-12.0, 4.0, -18.0),
		"subzone_id": Terms.SubzoneId.SUNLIT_PLAZA,
		"description": "A cozy one-room loft above the capital inn. Permanently yours.",
	}
	_plots["cottage_canal"] = {
		"plot_id": "cottage_canal",
		"display_name": "Canal Terrace Cottage",
		"tier": Terms.HomeTier.COTTAGE,
		"tier_name": Terms.home_tier_name(Terms.HomeTier.COTTAGE),
		"price": 180,
		"sell_value": 126,
		"placement_limit": 24,
		"has_garden": true,
		"garden_size": "cozy",
		"is_starting_home": false,
		"world_position": Vector3(10.0, 0.0, -18.0),
		"subzone_id": Terms.SubzoneId.CANAL_TERRACE,
		"description": "Sun-washed timber cottage overlooking the canal with a fenced flower garden.",
	}
	_plots["townhouse_guild"] = {
		"plot_id": "townhouse_guild",
		"display_name": "Guildhall Townhouse",
		"tier": Terms.HomeTier.TOWNHOUSE,
		"tier_name": Terms.home_tier_name(Terms.HomeTier.TOWNHOUSE),
		"price": 420,
		"sell_value": 294,
		"placement_limit": 36,
		"has_garden": true,
		"garden_size": "courtyard",
		"is_starting_home": false,
		"world_position": Vector3(-24.0, 0.0, -6.0),
		"subzone_id": Terms.SubzoneId.GUILDHALL_QUARTER,
		"description": "Two-story brick-and-oak residence near the Guildhall with a walled courtyard.",
	}
	_plots["manor_hill"] = {
		"plot_id": "manor_hill",
		"display_name": "Sunlit Hill Manor",
		"tier": Terms.HomeTier.MANOR,
		"tier_name": Terms.home_tier_name(Terms.HomeTier.MANOR),
		"price": 900,
		"sell_value": 630,
		"placement_limit": 60,
		"has_garden": true,
		"garden_size": "large",
		"is_starting_home": false,
		"world_position": Vector3(-28.0, 2.0, -24.0),
		"subzone_id": Terms.SubzoneId.ARTISAN_TERRACE,
		"description": "Spacious hillside estate with panoramic capital views and a large landscaped garden.",
	}


func _build_furnishing_catalog() -> void:
	_furnishing_catalog.clear()
	var items: Array[Dictionary] = [
		{
			"id": "oak_reading_chair",
			"display_name": "Oak Reading Chair",
			"category": "furniture",
			"placement_area": "indoor",
			"matching_set": "hearth_oak",
			"price": 18,
			"is_interactive": true,
			"interaction_effect": "sit_relax",
			"interaction_message": "You settle into the warm oak chair for a quiet moment.",
		},
		{
			"id": "hearth_woven_rug",
			"display_name": "Hearth Woven Rug",
			"category": "furniture",
			"placement_area": "indoor",
			"matching_set": "hearth_oak",
			"price": 22,
			"is_interactive": false,
			"interaction_effect": "",
			"interaction_message": "",
		},
		{
			"id": "cozy_bookshelf",
			"display_name": "Cozy Oak Bookshelf",
			"category": "furniture",
			"placement_area": "indoor",
			"matching_set": "hearth_oak",
			"price": 30,
			"is_interactive": true,
			"interaction_effect": "read_tome",
			"interaction_message": "You flip through pressed meadow flowers and travel journals.",
		},
		{
			"id": "lantern_stand",
			"display_name": "Artisan Lantern Stand",
			"category": "furniture",
			"placement_area": "both",
			"matching_set": "lantern_brass",
			"price": 25,
			"is_interactive": true,
			"interaction_effect": "toggle_lantern_glow",
			"interaction_message": "The brass lantern flares softly with warm amber light.",
		},
		{
			"id": "wall_tapestry",
			"display_name": "Sunlit Meadow Tapestry",
			"category": "collectible",
			"placement_area": "indoor",
			"matching_set": "meadow_bloom",
			"price": 35,
			"is_interactive": false,
			"interaction_effect": "",
			"interaction_message": "",
		},
		{
			"id": "music_box_collectible",
			"display_name": "Carved Fox Music Box",
			"category": "collectible",
			"placement_area": "indoor",
			"matching_set": "hearth_oak",
			"price": 45,
			"is_interactive": true,
			"interaction_effect": "play_chime",
			"interaction_message": "A gentle woodwind melody tinkles from the music box.",
		},
		{
			"id": "sunlit_trophy_pedestal",
			"display_name": "Sunlit Trophy Pedestal",
			"category": "collectible",
			"placement_area": "both",
			"matching_set": "lantern_brass",
			"price": 40,
			"is_interactive": true,
			"interaction_effect": "inspect_trophy",
			"interaction_message": "The polished brass plaque gleams proudly in the light.",
		},
		{
			"id": "garden_flower_planter",
			"display_name": "Garden Flower Planter",
			"category": "garden",
			"placement_area": "outdoor",
			"matching_set": "meadow_bloom",
			"price": 20,
			"is_interactive": true,
			"interaction_effect": "water_blooms",
			"interaction_message": "Tiny dewdrop petals perk up in the sunlight.",
		},
		{
			"id": "meadow_oak_bench",
			"display_name": "Meadow Garden Bench",
			"category": "garden",
			"placement_area": "outdoor",
			"matching_set": "meadow_bloom",
			"price": 28,
			"is_interactive": true,
			"interaction_effect": "sit_garden",
			"interaction_message": "You rest on the garden bench listening to capital fountain water.",
		},
		{
			"id": "stone_birdbath",
			"display_name": "Carved Stone Birdbath",
			"category": "garden",
			"placement_area": "outdoor",
			"matching_set": "meadow_bloom",
			"price": 34,
			"is_interactive": true,
			"interaction_effect": "ripple_water",
			"interaction_message": "Clear water ripples softly across the mossy stone basin.",
		},
	]
	for entry: Dictionary in items:
		_furnishing_catalog[str(entry["id"])] = entry


func get_plot_def(plot_id: String) -> Dictionary:
	if _plots.has(plot_id):
		return (_plots[plot_id] as Dictionary).duplicate(true)
	return {}


func get_all_plot_defs() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for key: String in _plots.keys():
		list.append((_plots[key] as Dictionary).duplicate(true))
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("tier", 0)) < int(b.get("tier", 0))
	)
	return list


func get_furnishing_def(furnishing_id: String) -> Dictionary:
	if _furnishing_catalog.has(furnishing_id):
		return (_furnishing_catalog[furnishing_id] as Dictionary).duplicate(true)
	return {}


func get_furnishing_catalog() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for key: String in _furnishing_catalog.keys():
		list.append((_furnishing_catalog[key] as Dictionary).duplicate(true))
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a.get("display_name", "")) < str(b.get("display_name", ""))
	)
	return list


func _ensure_states_dict(profile: RefCounted) -> Dictionary:
	if profile == null:
		return {}
	if not profile.has_meta(META_HOUSING_STATES):
		profile.set_meta(META_HOUSING_STATES, {})
	var states: Variant = profile.get_meta(META_HOUSING_STATES)
	if not (states is Dictionary):
		var fresh: Dictionary = {}
		profile.set_meta(META_HOUSING_STATES, fresh)
		return fresh
	return states as Dictionary


func _create_default_home_state(owner_player_id: int, plot_id: String) -> Dictionary:
	return {
		"instance_id": "home_p%d_%s" % [owner_player_id, plot_id],
		"owner_player_id": owner_player_id,
		"plot_id": plot_id,
		"placed_items": [],
		"wall_style": WALL_STYLES[0],
		"floor_style": FLOOR_STYLES[0],
		"lighting_style": LIGHTING_STYLES[0],
		"invited_player_ids": [],
		"active_visitors": [],
	}


func ensure_starting_home(profile: RefCounted) -> void:
	if profile == null:
		return
	var owned: Array = profile.get("owned_homes") as Array
	if not (STARTING_HOME_ID in owned):
		owned.append(STARTING_HOME_ID)
	var states: Dictionary = _ensure_states_dict(profile)
	if not states.has(STARTING_HOME_ID):
		states[STARTING_HOME_ID] = _create_default_home_state(int(profile.get("player_id")), STARTING_HOME_ID)


func owns_home(profile: RefCounted, plot_id: String) -> bool:
	if profile == null or plot_id.is_empty():
		return false
	ensure_starting_home(profile)
	var owned: Array = profile.get("owned_homes") as Array
	return plot_id in owned


func get_owned_homes(profile: RefCounted) -> Array[String]:
	var result: Array[String] = []
	if profile == null:
		return result
	ensure_starting_home(profile)
	var owned: Array = profile.get("owned_homes") as Array
	for h: Variant in owned:
		result.append(str(h))
	return result


func _get_mutable_home_state(owner_profile: RefCounted, plot_id: String) -> Dictionary:
	if not owns_home(owner_profile, plot_id):
		return {}
	var states: Dictionary = _ensure_states_dict(owner_profile)
	if not states.has(plot_id):
		states[plot_id] = _create_default_home_state(int(owner_profile.get("player_id")), plot_id)
	return states[plot_id] as Dictionary


func get_home_instance(owner_profile: RefCounted, plot_id: String) -> Dictionary:
	var state: Dictionary = _get_mutable_home_state(owner_profile, plot_id)
	if state.is_empty():
		return {}
	return state.duplicate(true)


func get_placed_count(owner_profile: RefCounted, plot_id: String) -> int:
	var state: Dictionary = _get_mutable_home_state(owner_profile, plot_id)
	if state.is_empty():
		return 0
	return (state.get("placed_items", []) as Array).size()


func get_placement_limit(plot_id: String) -> int:
	var pdef: Dictionary = get_plot_def(plot_id)
	return int(pdef.get("placement_limit", 12))


func browse_properties(profile: RefCounted = null) -> Array[Dictionary]:
	if profile != null:
		ensure_starting_home(profile)
	var listing: Array[Dictionary] = []
	for pdef: Dictionary in get_all_plot_defs():
		var entry: Dictionary = pdef.duplicate(true)
		var pid: String = str(entry.get("plot_id", ""))
		entry["owned"] = owns_home(profile, pid) if profile != null else false
		listing.append(entry)
	return listing


func preview_home(
	visitor_profile: RefCounted,
	plot_id: String,
	zone_id: Terms.ZoneId = Terms.ZoneId.MAIN_ZONE
) -> Dictionary:
	if visitor_profile == null or not _plots.has(plot_id):
		return {"success": false, "reason": "invalid_plot"}
	if zone_id != Terms.ZoneId.MAIN_ZONE:
		return {"success": false, "reason": "not_in_main_zone"}
	var pdef: Dictionary = get_plot_def(plot_id)
	return {
		"success": true,
		"mode": "preview",
		"plot_id": plot_id,
		"display_name": str(pdef.get("display_name", plot_id)),
		"price": int(pdef.get("price", 0)),
		"placement_limit": int(pdef.get("placement_limit", 12)),
		"has_garden": bool(pdef.get("has_garden", false)),
		"world_position": pdef.get("world_position", Vector3.ZERO),
		"can_modify": false,
		"can_access_storage": false,
	}


func buy_home(
	profile: RefCounted,
	plot_id: String,
	zone_id: Terms.ZoneId = Terms.ZoneId.MAIN_ZONE
) -> Dictionary:
	if profile == null or not _plots.has(plot_id):
		return {"success": false, "reason": "invalid_plot"}
	if zone_id != Terms.ZoneId.MAIN_ZONE:
		return {"success": false, "reason": "not_in_main_zone"}
	ensure_starting_home(profile)
	if owns_home(profile, plot_id):
		return {"success": false, "reason": "already_owned"}

	var pdef: Dictionary = get_plot_def(plot_id)
	var price: int = int(pdef.get("price", 0))
	var gold: int = int(profile.get("gold"))
	if gold < price:
		return {"success": false, "reason": "insufficient_gold", "price": price}

	profile.set("gold", gold - price)
	(profile.get("owned_homes") as Array).append(plot_id)
	var states: Dictionary = _ensure_states_dict(profile)
	states[plot_id] = _create_default_home_state(int(profile.get("player_id")), plot_id)

	var eb: Node = _autoload("EventBus")
	if eb != null:
		eb.emit_signal("home_updated", int(profile.get("player_id")), plot_id, "bought")

	return {
		"success": true,
		"reason": "purchased",
		"plot_id": plot_id,
		"gold_spent": price,
		"home": get_home_instance(profile, plot_id),
	}


func upgrade_home_structure(_profile: RefCounted, _plot_id: String) -> Dictionary:
	## Homes cannot be structurally expanded or upgraded; players buy another Home instead.
	return {
		"success": false,
		"reason": "structural_expansion_not_supported",
	}


func sell_home(
	profile: RefCounted,
	plot_id: String,
	zone_id: Terms.ZoneId = Terms.ZoneId.MAIN_ZONE
) -> Dictionary:
	if profile == null or not _plots.has(plot_id):
		return {"success": false, "reason": "invalid_plot"}
	if zone_id != Terms.ZoneId.MAIN_ZONE:
		return {"success": false, "reason": "not_in_main_zone"}
	ensure_starting_home(profile)
	if plot_id == STARTING_HOME_ID:
		return {"success": false, "reason": "starting_home_cannot_be_sold"}
	if not owns_home(profile, plot_id):
		return {"success": false, "reason": "not_owned"}

	var state: Dictionary = _get_mutable_home_state(profile, plot_id)
	var placed: Array = state.get("placed_items", []) as Array
	if not placed.is_empty():
		return {
			"success": false,
			"reason": "home_contains_furniture",
			"placed_count": placed.size(),
		}

	var pdef: Dictionary = get_plot_def(plot_id)
	var refund: int = int(pdef.get("sell_value", 0))
	profile.set("gold", int(profile.get("gold")) + refund)
	var owned: Array = profile.get("owned_homes") as Array
	owned.erase(plot_id)
	var states: Dictionary = _ensure_states_dict(profile)
	states.erase(plot_id)

	var eb: Node = _autoload("EventBus")
	if eb != null:
		eb.emit_signal("home_updated", int(profile.get("player_id")), plot_id, "sold")

	return {
		"success": true,
		"reason": "sold",
		"plot_id": plot_id,
		"gold_received": refund,
	}


func buy_furnishing(
	profile: RefCounted,
	furnishing_id: String,
	zone_id: Terms.ZoneId = Terms.ZoneId.MAIN_ZONE
) -> Dictionary:
	if profile == null or not _furnishing_catalog.has(furnishing_id):
		return {"success": false, "reason": "invalid_furnishing"}
	if zone_id != Terms.ZoneId.MAIN_ZONE:
		return {"success": false, "reason": "not_in_main_zone"}
	var fdef: Dictionary = get_furnishing_def(furnishing_id)
	var price: int = int(fdef.get("price", 20))
	var gold: int = int(profile.get("gold"))
	if gold < price:
		return {"success": false, "reason": "insufficient_gold", "price": price}
	if not _inv_mgr.has_inventory_space(profile, 1):
		return {"success": false, "reason": "inventory_full"}

	var item_dict: Dictionary = {
		"type": "furnishing",
		"uid": "furn_%d_%s" % [Time.get_ticks_usec(), furnishing_id],
		"furnishing_id": furnishing_id,
		"template_id": furnishing_id,
		"display_name": str(fdef.get("display_name", furnishing_id)),
		"name": str(fdef.get("display_name", furnishing_id)),
		"placement_area": str(fdef.get("placement_area", "indoor")),
		"matching_set": str(fdef.get("matching_set", "")),
		"is_interactive": bool(fdef.get("is_interactive", false)),
		"gold_value": price,
	}
	if not _inv_mgr.add_item_dict(profile, item_dict):
		return {"success": false, "reason": "inventory_full"}
	profile.set("gold", gold - price)
	return {
		"success": true,
		"reason": "bought",
		"furnishing_id": furnishing_id,
		"gold_spent": price,
		"item_data": item_dict,
	}


func _is_owner_acting(owner_profile: RefCounted, actor_profile: RefCounted) -> bool:
	if owner_profile == null:
		return false
	if actor_profile == null:
		return true
	return actor_profile == owner_profile and int(actor_profile.get("player_id")) == int(owner_profile.get("player_id"))


func _find_furnishing_in_inventory_index(profile: RefCounted, furnishing_id: String) -> int:
	if profile == null:
		return -1
	var inv: Array = profile.get("inventory") as Array
	for i: int in range(inv.size()):
		var entry: Variant = inv[i]
		if entry is Dictionary:
			var d: Dictionary = entry as Dictionary
			if str(d.get("type", "")) == "furnishing" and str(d.get("furnishing_id", d.get("template_id", ""))) == furnishing_id:
				return i
	return -1


func place_furnishing(
	owner_profile: RefCounted,
	plot_id: String,
	furnishing_id: String,
	area: String = "indoor",
	position: Vector2 = Vector2.ZERO,
	actor_profile: RefCounted = null,
	require_owned_item: bool = false
) -> Dictionary:
	if not _is_owner_acting(owner_profile, actor_profile):
		return {"success": false, "reason": "visitor_modification_forbidden"}
	if not owns_home(owner_profile, plot_id):
		return {"success": false, "reason": "not_owned"}
	if not _furnishing_catalog.has(furnishing_id):
		return {"success": false, "reason": "unknown_furnishing"}

	var pdef: Dictionary = get_plot_def(plot_id)
	var fdef: Dictionary = get_furnishing_def(furnishing_id)
	var normalized_area: String = area.to_lower()
	if normalized_area != "indoor" and normalized_area != "outdoor":
		return {"success": false, "reason": "invalid_area"}

	if normalized_area == "outdoor" and not bool(pdef.get("has_garden", false)):
		return {"success": false, "reason": "no_outdoor_garden"}

	var allowed_area: String = str(fdef.get("placement_area", "indoor"))
	if allowed_area != "both" and allowed_area != normalized_area:
		return {"success": false, "reason": "incompatible_placement_area"}

	var state: Dictionary = _get_mutable_home_state(owner_profile, plot_id)
	var placed: Array = state.get("placed_items", []) as Array
	var limit: int = int(pdef.get("placement_limit", 12))
	if placed.size() >= limit:
		return {"success": false, "reason": "placement_limit_reached", "limit": limit}

	var consumed_from_inv: bool = false
	var inv_idx: int = _find_furnishing_in_inventory_index(owner_profile, furnishing_id)
	if inv_idx >= 0:
		var inv: Array = owner_profile.get("inventory") as Array
		inv.remove_at(inv_idx)
		consumed_from_inv = true
	elif require_owned_item:
		return {"success": false, "reason": "furnishing_not_in_inventory"}

	var placed_uid: String = _next_placed_uid()
	var entry: Dictionary = {
		"placed_uid": placed_uid,
		"furnishing_id": furnishing_id,
		"display_name": str(fdef.get("display_name", furnishing_id)),
		"category": str(fdef.get("category", "furniture")),
		"matching_set": str(fdef.get("matching_set", "")),
		"area": normalized_area,
		"position": {"x": position.x, "y": position.y},
		"is_interactive": bool(fdef.get("is_interactive", false)),
		"interaction_effect": str(fdef.get("interaction_effect", "")),
		"interaction_message": str(fdef.get("interaction_message", "")),
		"from_inventory": consumed_from_inv,
	}
	placed.append(entry)

	var eb: Node = _autoload("EventBus")
	if eb != null:
		eb.emit_signal("home_updated", int(owner_profile.get("player_id")), plot_id, "furnishing_placed")

	return {
		"success": true,
		"reason": "placed",
		"placed_uid": placed_uid,
		"entry": entry.duplicate(true),
		"placed_count": placed.size(),
		"placement_limit": limit,
	}


func move_furnishing(
	owner_profile: RefCounted,
	plot_id: String,
	placed_uid: String,
	new_position: Vector2,
	new_area: String = "",
	actor_profile: RefCounted = null
) -> Dictionary:
	if not _is_owner_acting(owner_profile, actor_profile):
		return {"success": false, "reason": "visitor_modification_forbidden"}
	if not owns_home(owner_profile, plot_id):
		return {"success": false, "reason": "not_owned"}

	var state: Dictionary = _get_mutable_home_state(owner_profile, plot_id)
	var placed: Array = state.get("placed_items", []) as Array
	for item_val: Variant in placed:
		if item_val is Dictionary and str((item_val as Dictionary).get("placed_uid", "")) == placed_uid:
			var item: Dictionary = item_val as Dictionary
			if not new_area.is_empty():
				var norm: String = new_area.to_lower()
				if norm == "outdoor" and not bool(get_plot_def(plot_id).get("has_garden", false)):
					return {"success": false, "reason": "no_outdoor_garden"}
				var fdef: Dictionary = get_furnishing_def(str(item.get("furnishing_id", "")))
				var allowed_area: String = str(fdef.get("placement_area", "indoor"))
				if allowed_area != "both" and allowed_area != norm:
					return {"success": false, "reason": "incompatible_placement_area"}
				item["area"] = norm
			item["position"] = {"x": new_position.x, "y": new_position.y}
			var eb: Node = _autoload("EventBus")
			if eb != null:
				eb.emit_signal("home_updated", int(owner_profile.get("player_id")), plot_id, "furnishing_moved")
			return {"success": true, "reason": "moved", "entry": item.duplicate(true)}
	return {"success": false, "reason": "placed_item_not_found"}


func remove_furnishing(
	owner_profile: RefCounted,
	plot_id: String,
	placed_uid: String,
	actor_profile: RefCounted = null
) -> Dictionary:
	if not _is_owner_acting(owner_profile, actor_profile):
		return {"success": false, "reason": "visitor_modification_forbidden"}
	if not owns_home(owner_profile, plot_id):
		return {"success": false, "reason": "not_owned"}

	var state: Dictionary = _get_mutable_home_state(owner_profile, plot_id)
	var placed: Array = state.get("placed_items", []) as Array
	for i: int in range(placed.size()):
		var item_val: Variant = placed[i]
		if item_val is Dictionary and str((item_val as Dictionary).get("placed_uid", "")) == placed_uid:
			var removed: Dictionary = (item_val as Dictionary).duplicate(true)
			placed.remove_at(i)
			if bool(removed.get("from_inventory", false)) and _inv_mgr.has_inventory_space(owner_profile, 1):
				var fid: String = str(removed.get("furnishing_id", ""))
				var fdef: Dictionary = get_furnishing_def(fid)
				_inv_mgr.add_item_dict(owner_profile, {
					"type": "furnishing",
					"uid": "furn_%d_%s" % [Time.get_ticks_usec(), fid],
					"furnishing_id": fid,
					"template_id": fid,
					"display_name": str(removed.get("display_name", fid)),
					"name": str(removed.get("display_name", fid)),
					"placement_area": str(fdef.get("placement_area", "indoor")),
					"matching_set": str(fdef.get("matching_set", "")),
					"is_interactive": bool(removed.get("is_interactive", false)),
					"gold_value": int(fdef.get("price", 20)),
				})
			var eb: Node = _autoload("EventBus")
			if eb != null:
				eb.emit_signal("home_updated", int(owner_profile.get("player_id")), plot_id, "furnishing_removed")
			return {
				"success": true,
				"reason": "removed",
				"removed": removed,
				"placed_count": placed.size(),
			}
	return {"success": false, "reason": "placed_item_not_found"}


func set_wall_style(
	owner_profile: RefCounted,
	plot_id: String,
	style_id: String,
	actor_profile: RefCounted = null
) -> Dictionary:
	if not _is_owner_acting(owner_profile, actor_profile):
		return {"success": false, "reason": "visitor_modification_forbidden"}
	if not owns_home(owner_profile, plot_id):
		return {"success": false, "reason": "not_owned"}
	if not (style_id in WALL_STYLES):
		return {"success": false, "reason": "invalid_wall_style"}
	var state: Dictionary = _get_mutable_home_state(owner_profile, plot_id)
	state["wall_style"] = style_id
	var eb: Node = _autoload("EventBus")
	if eb != null:
		eb.emit_signal("home_updated", int(owner_profile.get("player_id")), plot_id, "wall_style_changed")
	return {"success": true, "wall_style": style_id, "placed_count": (state.get("placed_items", []) as Array).size()}


func set_floor_style(
	owner_profile: RefCounted,
	plot_id: String,
	style_id: String,
	actor_profile: RefCounted = null
) -> Dictionary:
	if not _is_owner_acting(owner_profile, actor_profile):
		return {"success": false, "reason": "visitor_modification_forbidden"}
	if not owns_home(owner_profile, plot_id):
		return {"success": false, "reason": "not_owned"}
	if not (style_id in FLOOR_STYLES):
		return {"success": false, "reason": "invalid_floor_style"}
	var state: Dictionary = _get_mutable_home_state(owner_profile, plot_id)
	state["floor_style"] = style_id
	var eb: Node = _autoload("EventBus")
	if eb != null:
		eb.emit_signal("home_updated", int(owner_profile.get("player_id")), plot_id, "floor_style_changed")
	return {"success": true, "floor_style": style_id, "placed_count": (state.get("placed_items", []) as Array).size()}


func set_lighting_style(
	owner_profile: RefCounted,
	plot_id: String,
	style_id: String,
	actor_profile: RefCounted = null
) -> Dictionary:
	if not _is_owner_acting(owner_profile, actor_profile):
		return {"success": false, "reason": "visitor_modification_forbidden"}
	if not owns_home(owner_profile, plot_id):
		return {"success": false, "reason": "not_owned"}
	if not (style_id in LIGHTING_STYLES):
		return {"success": false, "reason": "invalid_lighting_style"}
	var state: Dictionary = _get_mutable_home_state(owner_profile, plot_id)
	state["lighting_style"] = style_id
	var eb: Node = _autoload("EventBus")
	if eb != null:
		eb.emit_signal("home_updated", int(owner_profile.get("player_id")), plot_id, "lighting_style_changed")
	return {"success": true, "lighting_style": style_id, "placed_count": (state.get("placed_items", []) as Array).size()}


func get_coordinated_sets(owner_profile: RefCounted, plot_id: String) -> Dictionary:
	var state: Dictionary = _get_mutable_home_state(owner_profile, plot_id)
	if state.is_empty():
		return {}
	var counts: Dictionary = {}
	for item_val: Variant in state.get("placed_items", []):
		if item_val is Dictionary:
			var s_name: String = str((item_val as Dictionary).get("matching_set", ""))
			if not s_name.is_empty():
				counts[s_name] = int(counts.get(s_name, 0)) + 1
	return counts


func interact_with_decoration(
	actor_profile: RefCounted,
	owner_profile: RefCounted,
	plot_id: String,
	placed_uid: String
) -> Dictionary:
	if actor_profile == null or owner_profile == null or not owns_home(owner_profile, plot_id):
		return {"success": false, "reason": "invalid_home"}

	var is_owner: bool = _is_owner_acting(owner_profile, actor_profile)
	var state: Dictionary = _get_mutable_home_state(owner_profile, plot_id)
	if not is_owner:
		var actor_id: int = int(actor_profile.get("player_id"))
		var invited: Array = state.get("invited_player_ids", []) as Array
		var active: Array = state.get("active_visitors", []) as Array
		if not (actor_id in invited) and not (actor_id in active):
			return {"success": false, "reason": "not_invited"}

	for item_val: Variant in state.get("placed_items", []):
		if item_val is Dictionary and str((item_val as Dictionary).get("placed_uid", "")) == placed_uid:
			var item: Dictionary = item_val as Dictionary
			if not bool(item.get("is_interactive", false)):
				return {
					"success": false,
					"reason": "not_interactive",
					"display_name": str(item.get("display_name", "")),
				}
			var effect: String = str(item.get("interaction_effect", "sparkle"))
			var message: String = str(item.get("interaction_message", "You admire the collectible."))
			var eb: Node = _autoload("EventBus")
			if eb != null:
				var pdef: Dictionary = get_plot_def(plot_id)
				eb.emit_signal("sfx_requested", "home_" + effect, pdef.get("world_position", Vector3.ZERO))
			return {
				"success": true,
				"effect": effect,
				"message": message,
				"display_name": str(item.get("display_name", "")),
				"visitor_interaction": not is_owner,
			}
	return {"success": false, "reason": "placed_item_not_found"}


# ---------------------------------------------------------------------------
# Personal Storage (Shared across all Homes of same character, separate from Bank)
# ---------------------------------------------------------------------------

func get_personal_storage(
	actor_profile: RefCounted,
	owner_profile: RefCounted,
	plot_id: String
) -> Dictionary:
	if not _is_owner_acting(owner_profile, actor_profile):
		return {"success": false, "reason": "visitor_storage_forbidden", "items": []}
	if not owns_home(owner_profile, plot_id):
		return {"success": false, "reason": "not_owned", "items": []}
	var storage: Array = owner_profile.get("personal_storage") as Array
	return {
		"success": true,
		"items": storage.duplicate(true),
		"count": storage.size(),
	}


func deposit_to_personal_storage(
	actor_profile: RefCounted,
	owner_profile: RefCounted,
	plot_id: String,
	item_uid: String
) -> Dictionary:
	if not _is_owner_acting(owner_profile, actor_profile):
		return {"success": false, "reason": "visitor_storage_forbidden"}
	if not owns_home(owner_profile, plot_id):
		return {"success": false, "reason": "not_owned"}
	var idx: int = _inv_mgr.find_item_index(owner_profile, item_uid)
	if idx < 0:
		return {"success": false, "reason": "item_not_in_inventory"}
	var inv: Array = owner_profile.get("inventory") as Array
	var item_dict: Dictionary = (inv[idx] as Dictionary).duplicate(true)
	inv.remove_at(idx)
	var storage: Array = owner_profile.get("personal_storage") as Array
	storage.append(item_dict)
	return {
		"success": true,
		"reason": "deposited",
		"item_data": item_dict,
		"storage_count": storage.size(),
	}


func withdraw_from_personal_storage(
	actor_profile: RefCounted,
	owner_profile: RefCounted,
	plot_id: String,
	storage_index: int
) -> Dictionary:
	if not _is_owner_acting(owner_profile, actor_profile):
		return {"success": false, "reason": "visitor_storage_forbidden"}
	if not owns_home(owner_profile, plot_id):
		return {"success": false, "reason": "not_owned"}
	var storage: Array = owner_profile.get("personal_storage") as Array
	if storage_index < 0 or storage_index >= storage.size():
		return {"success": false, "reason": "invalid_storage_index"}
	if not _inv_mgr.has_inventory_space(owner_profile, 1):
		return {"success": false, "reason": "inventory_full"}
	var item_dict: Dictionary = (storage[storage_index] as Dictionary).duplicate(true)
	if not _inv_mgr.add_item_dict(owner_profile, item_dict):
		return {"success": false, "reason": "inventory_full"}
	storage.remove_at(storage_index)
	return {
		"success": true,
		"reason": "withdrawn",
		"item_data": item_dict,
		"storage_count": storage.size(),
	}


# ---------------------------------------------------------------------------
# Multiplayer Housing (Invite & Visit, Instanced per owner_player_id)
# ---------------------------------------------------------------------------

func invite_visitor(owner_profile: RefCounted, plot_id: String, visitor_player_id: int) -> Dictionary:
	if not owns_home(owner_profile, plot_id):
		return {"success": false, "reason": "not_owned"}
	if visitor_player_id == int(owner_profile.get("player_id")):
		return {"success": false, "reason": "cannot_invite_self"}
	var state: Dictionary = _get_mutable_home_state(owner_profile, plot_id)
	var invited: Array = state.get("invited_player_ids", []) as Array
	if not (visitor_player_id in invited):
		invited.append(visitor_player_id)
	return {
		"success": true,
		"plot_id": plot_id,
		"visitor_player_id": visitor_player_id,
	}


func revoke_visitor(owner_profile: RefCounted, plot_id: String, visitor_player_id: int) -> Dictionary:
	if not owns_home(owner_profile, plot_id):
		return {"success": false, "reason": "not_owned"}
	var state: Dictionary = _get_mutable_home_state(owner_profile, plot_id)
	(state.get("invited_player_ids", []) as Array).erase(visitor_player_id)
	(state.get("active_visitors", []) as Array).erase(visitor_player_id)
	return {"success": true}


func enter_home(
	visitor_profile: RefCounted,
	owner_profile: RefCounted,
	plot_id: String
) -> Dictionary:
	if visitor_profile == null or owner_profile == null:
		return {"success": false, "reason": "invalid_request"}
	if not owns_home(owner_profile, plot_id):
		return {"success": false, "reason": "not_owned"}

	var is_owner: bool = _is_owner_acting(owner_profile, visitor_profile)
	var state: Dictionary = _get_mutable_home_state(owner_profile, plot_id)
	var visitor_id: int = int(visitor_profile.get("player_id"))
	if not is_owner:
		var invited: Array = state.get("invited_player_ids", []) as Array
		if not (visitor_id in invited):
			return {"success": false, "reason": "not_invited"}
		var active: Array = state.get("active_visitors", []) as Array
		if not (visitor_id in active):
			active.append(visitor_id)

	return {
		"success": true,
		"instance_id": str(state.get("instance_id", "")),
		"owner_player_id": int(owner_profile.get("player_id")),
		"plot_id": plot_id,
		"is_owner": is_owner,
		"can_modify_furnishings": is_owner,
		"can_access_personal_storage": is_owner,
		"can_interact_with_decorations": true,
	}


func leave_home(
	visitor_profile: RefCounted,
	owner_profile: RefCounted,
	plot_id: String
) -> Dictionary:
	if visitor_profile == null or owner_profile == null or not owns_home(owner_profile, plot_id):
		return {"success": false, "reason": "invalid_request"}
	var state: Dictionary = _get_mutable_home_state(owner_profile, plot_id)
	(state.get("active_visitors", []) as Array).erase(int(visitor_profile.get("player_id")))
	return {"success": true}


func get_active_visitors(owner_profile: RefCounted, plot_id: String) -> Array[int]:
	var result: Array[int] = []
	var state: Dictionary = _get_mutable_home_state(owner_profile, plot_id)
	if state.is_empty():
		return result
	for v: Variant in state.get("active_visitors", []):
		result.append(int(v))
	return result
