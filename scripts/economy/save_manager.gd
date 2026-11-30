class_name SaveManager
extends RefCounted
## Persistent save/load manager for up to 5 separate character slots (0..4)
## plus shared account state (10-slot Bank, unlocked animal species, and
## Stitching Shop appearance catalog). Supports automatic & manual saving.

const MAX_CHARACTER_SLOTS: int = 5
const DEFAULT_SAVE_DIR: String = "user://saves"
const ACCOUNT_FILENAME: String = "account_shared.json"
const SAVE_VERSION: int = 1

var save_dir: String = DEFAULT_SAVE_DIR


func _init(p_save_dir: String = DEFAULT_SAVE_DIR) -> void:
	save_dir = p_save_dir if not p_save_dir.is_empty() else DEFAULT_SAVE_DIR


static func _autoload(node_name: String) -> Node:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null:
		return tree.root.get_node_or_null(node_name)
	return null


static func _resolve_dir(custom_dir: String) -> String:
	return custom_dir if not custom_dir.is_empty() else DEFAULT_SAVE_DIR


static func _ensure_dir(dir_path: String) -> bool:
	var err: Error = DirAccess.make_dir_recursive_absolute(dir_path)
	return err == OK


static func get_character_file_path(slot: int, custom_dir: String = DEFAULT_SAVE_DIR) -> String:
	return _resolve_dir(custom_dir).path_join("character_slot_%d.json" % slot)


static func get_account_file_path(custom_dir: String = DEFAULT_SAVE_DIR) -> String:
	return _resolve_dir(custom_dir).path_join(ACCOUNT_FILENAME)


static func _write_json(file_path: String, payload: Dictionary) -> bool:
	var dir_path: String = file_path.get_base_dir()
	if not _ensure_dir(dir_path):
		return false
	var f: FileAccess = FileAccess.open(file_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(payload, "\t"))
	f.close()
	return true


static func _read_json(file_path: String) -> Dictionary:
	if not FileAccess.file_exists(file_path):
		return {}
	var f: FileAccess = FileAccess.open(file_path, FileAccess.READ)
	if f == null:
		return {}
	var text: String = f.get_as_text()
	f.close()
	if text.is_empty():
		return {}
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		return parsed as Dictionary
	return {}


static func save_character_to_dir(profile: RefCounted, custom_dir: String = DEFAULT_SAVE_DIR) -> bool:
	if profile == null:
		return false
	var slot: int = int(profile.get("character_slot"))
	if slot < 0 or slot >= MAX_CHARACTER_SLOTS:
		return false
	var inv_capacity: int = InventoryManager.DEFAULT_INVENTORY_CAPACITY
	if profile.has_meta(InventoryManager.META_CAPACITY_KEY):
		inv_capacity = maxi(1, int(profile.get_meta(InventoryManager.META_CAPACITY_KEY)))
	var payload: Dictionary = {
		"version": SAVE_VERSION,
		"slot": slot,
		"saved_at_unix": int(Time.get_unix_time_from_system()),
		"inventory_capacity": inv_capacity,
		"profile": profile.call("to_dict") as Dictionary,
	}
	return _write_json(get_character_file_path(slot, custom_dir), payload)


static func load_character_from_dir(slot: int, custom_dir: String = DEFAULT_SAVE_DIR) -> RefCounted:
	if slot < 0 or slot >= MAX_CHARACTER_SLOTS:
		return null
	var payload: Dictionary = _read_json(get_character_file_path(slot, custom_dir))
	if payload.is_empty() or not payload.has("profile"):
		return null
	var raw_profile: Variant = payload.get("profile", {})
	if not (raw_profile is Dictionary):
		return null
	var coop_script: GDScript = load("res://scripts/core/coop_session.gd") as GDScript
	if coop_script == null:
		return null
	var profile: RefCounted = coop_script.call("deserialize_profile_dict", raw_profile as Dictionary) as RefCounted
	profile.set("character_slot", slot)
	var cap: int = int(payload.get("inventory_capacity", InventoryManager.DEFAULT_INVENTORY_CAPACITY))
	profile.set_meta(InventoryManager.META_CAPACITY_KEY, maxi(1, cap))
	return profile


static func delete_character_from_dir(slot: int, custom_dir: String = DEFAULT_SAVE_DIR) -> bool:
	if slot < 0 or slot >= MAX_CHARACTER_SLOTS:
		return false
	var path: String = get_character_file_path(slot, custom_dir)
	if not FileAccess.file_exists(path):
		return false
	return DirAccess.remove_absolute(path) == OK


static func has_character_save(slot: int, custom_dir: String = DEFAULT_SAVE_DIR) -> bool:
	if slot < 0 or slot >= MAX_CHARACTER_SLOTS:
		return false
	return FileAccess.file_exists(get_character_file_path(slot, custom_dir))


static func list_character_slots(custom_dir: String = DEFAULT_SAVE_DIR) -> Array[Dictionary]:
	var slots: Array[Dictionary] = []
	for slot: int in range(MAX_CHARACTER_SLOTS):
		var path: String = get_character_file_path(slot, custom_dir)
		if not FileAccess.file_exists(path):
			slots.append({
				"slot": slot,
				"exists": false,
				"display_name": "",
				"species": int(Terms.SpeciesId.FOX),
				"level": 0,
				"current_zone": int(Terms.ZoneId.MAIN_ZONE),
				"saved_at_unix": 0,
			})
			continue
		var payload: Dictionary = _read_json(path)
		var prof: Dictionary = payload.get("profile", {}) as Dictionary
		slots.append({
			"slot": slot,
			"exists": not prof.is_empty(),
			"display_name": str(prof.get("display_name", "Adventurer")),
			"species": int(prof.get("species", int(Terms.SpeciesId.FOX))),
			"level": int(prof.get("level", 1)),
			"current_zone": int(prof.get("current_zone", int(Terms.ZoneId.MAIN_ZONE))),
			"saved_at_unix": int(payload.get("saved_at_unix", 0)),
		})
	return slots


static func save_account_to_dir(custom_dir: String = DEFAULT_SAVE_DIR) -> bool:
	var coop: Node = _autoload("CoopSession")
	if coop == null:
		return false
	var payload: Dictionary = {
		"version": SAVE_VERSION,
		"saved_at_unix": int(Time.get_unix_time_from_system()),
		"account": coop.call("account_to_dict") as Dictionary,
	}
	return _write_json(get_account_file_path(custom_dir), payload)


static func load_account_from_dir(custom_dir: String = DEFAULT_SAVE_DIR) -> bool:
	var coop: Node = _autoload("CoopSession")
	if coop == null:
		return false
	var payload: Dictionary = _read_json(get_account_file_path(custom_dir))
	if payload.is_empty() or not payload.has("account"):
		return false
	var raw_acc: Variant = payload.get("account", {})
	if not (raw_acc is Dictionary):
		return false
	coop.call("account_from_dict", raw_acc as Dictionary)
	return true


static func auto_save(profiles: Array = [], custom_dir: String = DEFAULT_SAVE_DIR) -> bool:
	var target_profiles: Array = profiles
	var coop: Node = _autoload("CoopSession")
	if target_profiles.is_empty() and coop != null:
		target_profiles = coop.call("get_all_players") as Array

	var ok: bool = save_account_to_dir(custom_dir)
	var primary_slot: int = 0
	var first_set: bool = false
	for p_val: Variant in target_profiles:
		var prof: RefCounted = p_val as RefCounted
		if prof == null:
			continue
		if not first_set:
			primary_slot = int(prof.get("character_slot"))
			first_set = true
		if not save_character_to_dir(prof, custom_dir):
			ok = false
	var eb: Node = _autoload("EventBus")
	if eb != null:
		eb.emit_signal("save_completed", primary_slot, true, ok)
	return ok


static func can_manual_save(zone_id: Terms.ZoneId, at_fast_travel_camp: bool = false) -> bool:
	return zone_id == Terms.ZoneId.MAIN_ZONE or at_fast_travel_camp


static func manual_save(
	profiles: Array = [],
	zone_id: Terms.ZoneId = Terms.ZoneId.MAIN_ZONE,
	at_fast_travel_camp: bool = false,
	custom_dir: String = DEFAULT_SAVE_DIR
) -> bool:
	var target_profiles: Array = profiles
	var coop: Node = _autoload("CoopSession")
	if target_profiles.is_empty() and coop != null:
		target_profiles = coop.call("get_all_players") as Array
	var primary_slot: int = 0
	if not target_profiles.is_empty() and target_profiles[0] is RefCounted:
		primary_slot = int((target_profiles[0] as RefCounted).get("character_slot"))

	var eb: Node = _autoload("EventBus")
	if not can_manual_save(zone_id, at_fast_travel_camp):
		if eb != null:
			eb.emit_signal("save_completed", primary_slot, false, false)
		return false

	var ok: bool = save_account_to_dir(custom_dir)
	for p_val: Variant in target_profiles:
		var prof: RefCounted = p_val as RefCounted
		if prof == null:
			continue
		if not save_character_to_dir(prof, custom_dir):
			ok = false
	if eb != null:
		eb.emit_signal("save_completed", primary_slot, false, ok)
	return ok


# ---------------------------------------------------------------------------
# Instance convenience wrappers using self.save_dir
# ---------------------------------------------------------------------------

func save_character(profile: RefCounted) -> bool:
	return save_character_to_dir(profile, save_dir)


func load_character(slot: int) -> RefCounted:
	return load_character_from_dir(slot, save_dir)


func delete_character(slot: int) -> bool:
	return delete_character_from_dir(slot, save_dir)


func save_account() -> bool:
	return save_account_to_dir(save_dir)


func load_account() -> bool:
	return load_account_from_dir(save_dir)


func list_slots() -> Array[Dictionary]:
	return list_character_slots(save_dir)


func trigger_auto_save(profiles: Array = []) -> bool:
	return auto_save(profiles, save_dir)


func trigger_manual_save(
	profiles: Array = [],
	zone_id: Terms.ZoneId = Terms.ZoneId.MAIN_ZONE,
	at_fast_travel_camp: bool = false
) -> bool:
	return manual_save(profiles, zone_id, at_fast_travel_camp, save_dir)
