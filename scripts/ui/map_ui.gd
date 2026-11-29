class_name MapUI
extends CanvasLayer
## Full-screen Zone Map and World Map (with Caravan Fast Travel selection mode,
## red-dot player marker, per-character fog of war + faded approximate previews,
## hidden secrets revealed only on personal discovery, general quest hint circles,
## Caravan Travel Transition overlay, and couch vs online/hybrid pause rules).

signal map_opened(player_id: int, mode: String)
signal map_closed(player_id: int)
signal fast_travel_selected(player_id: int, point_id: String, target_position: Vector3)

const COLOR_BACKDROP: Color = Color(0.05, 0.04, 0.03, 0.84)
const COLOR_PANEL_BG: Color = Color(0.14, 0.11, 0.09, 0.96)
const COLOR_BORDER: Color = Color(0.84, 0.68, 0.34, 0.88)
const COLOR_CREAM: Color = Color(0.96, 0.91, 0.80)
const COLOR_MUTED: Color = Color(0.76, 0.70, 0.60)
const COLOR_GOLD: Color = Color(0.96, 0.78, 0.32)
const COLOR_RED_DOT: Color = Color(0.96, 0.22, 0.22)
const COLOR_QUEST_CIRCLE: Color = Color(0.98, 0.80, 0.26, 0.32)

const FOG_CELL_SIZE: float = 8.0
const DEFAULT_REVEAL_RADIUS: float = 13.0

# World bounds for Zone Map projection
const MAIN_ZONE_RECT: Rect2 = Rect2(-48.0, -48.0, 84.0, 68.0) # X=-48..+36, Z=-48..+20
const MEADOW_ZONE_RECT: Rect2 = Rect2(-52.0, 20.0, 104.0, 122.0) # X=-52..+52, Z=+20..+142

var _is_open: bool = false
var _active_player_id: int = 0
var _mode: String = "zone" # "zone", "world", "fast_travel"
var _is_couch_only: bool = true
var _paused_by_map: bool = false
var _travel_transition_active: bool = false
var _travel_transition_text: String = ""
var _travel_transition_timer: float = 0.0

# Per-character fog-of-war revealed cells:
# player_id (int) -> zone_id (int) -> Dictionary of Vector2i -> true
var _fog_revealed_cells: Dictionary = {}

# Optional bound systems for richer live data
var _zone_manager: ZoneManager = null
var _quest_manager: QuestManager = null
var _secret_catalog: Array[Dictionary] = []
var _subzone_catalog: Array[Dictionary] = []

var _root: Control
var _main_panel: PanelContainer
var _title_label: Label
var _player_label: Label
var _mode_zone_btn: Button
var _mode_world_btn: Button
var _close_btn: Button
var _map_canvas: Control
var _sidebar_box: VBoxContainer
var _travel_list_box: VBoxContainer
var _legend_label: Label
var _travel_overlay: PanelContainer
var _travel_overlay_label: Label
var _prompt_bar: HBoxContainer


class MapCanvas extends Control:
	var owner_ui: MapUI = null

	func _draw() -> void:
		if owner_ui != null:
			owner_ui._draw_map_canvas(self)


func _init() -> void:
	layer = 22
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_build_ui()
	visible = _is_open


func _unhandled_input(event: InputEvent) -> void:
	if not _is_open or not visible:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("map"):
		close_map()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_tab_prev") or event.is_action_pressed("ui_tab_next"):
		switch_mode("world" if _mode == "zone" else "zone")
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if _travel_transition_active and delta > 0.0:
		_travel_transition_timer -= delta
		if _travel_transition_timer <= 0.0:
			finish_travel_transition()


func _get_autoload(node_name: String) -> Node:
	if is_inside_tree():
		return get_tree().root.get_node_or_null(node_name)
	var ml: MainLoop = Engine.get_main_loop()
	if ml is SceneTree:
		return (ml as SceneTree).root.get_node_or_null(node_name)
	return null


func bind_systems(zone_mgr: ZoneManager, quest_mgr: QuestManager = null, wild_data: Dictionary = {}) -> void:
	_zone_manager = zone_mgr
	_quest_manager = quest_mgr
	if _zone_manager != null:
		if not _zone_manager.secret_markers.is_empty():
			_secret_catalog = _zone_manager.secret_markers.duplicate(true)
		if not _zone_manager.subzone_regions.is_empty():
			_subzone_catalog = _zone_manager.subzone_regions.duplicate(true)
	if not wild_data.is_empty():
		var sec: Array = wild_data.get("secret_markers", []) as Array
		if not sec.is_empty():
			_secret_catalog = sec.duplicate(true)
		var regs: Array = wild_data.get("subzone_regions", []) as Array
		if not regs.is_empty():
			_subzone_catalog = regs.duplicate(true)


func register_secrets(markers: Array[Dictionary]) -> void:
	_secret_catalog = markers.duplicate(true)


func register_subzones(regions: Array[Dictionary]) -> void:
	_subzone_catalog = regions.duplicate(true)


func open_map(
	player_id: int = 0,
	mode: String = "zone",
	is_couch_only: bool = true
) -> void:
	_active_player_id = player_id
	_mode = mode if mode in ["zone", "world", "fast_travel"] else "zone"
	_is_couch_only = is_couch_only
	_is_open = true
	visible = true

	# Reveal fog around the player's current position & discovered subzones
	_sync_player_fog_from_profile(player_id)

	# Pause behavior per design/settings.md:
	# Local Couch Play pauses locally; Online/Hybrid co-op does not pause shared world.
	var ws: Node = _get_autoload("WorldState")
	if _is_couch_only and ws != null and not bool(ws.get("is_paused")):
		ws.call("set_paused", true, player_id)
		if is_inside_tree():
			get_tree().paused = true
		_paused_by_map = true
	else:
		_paused_by_map = false

	var bus: Node = _get_autoload("EventBus")
	if bus != null:
		bus.emit_signal("map_toggled", player_id, _mode, true)

	_refresh_ui()
	map_opened.emit(player_id, _mode)


func open_fast_travel(
	player_id: int = 0,
	is_couch_only: bool = true
) -> void:
	open_map(player_id, "fast_travel", is_couch_only)


func close_map() -> void:
	if not _is_open:
		return
	_is_open = false
	visible = false

	if _paused_by_map:
		var ws: Node = _get_autoload("WorldState")
		if ws != null:
			ws.call("set_paused", false, _active_player_id)
		if is_inside_tree():
			get_tree().paused = false
		_paused_by_map = false

	var bus: Node = _get_autoload("EventBus")
	if bus != null:
		bus.emit_signal("map_toggled", _active_player_id, _mode, false)
	map_closed.emit(_active_player_id)


func switch_mode(mode: String) -> void:
	if mode in ["zone", "world", "fast_travel"]:
		_mode = mode
		_refresh_ui()


func is_open() -> bool:
	return _is_open


func get_mode() -> String:
	return _mode


func get_active_player_id() -> int:
	return _active_player_id


func did_pause_world() -> bool:
	return _paused_by_map


func is_travel_transition_active() -> bool:
	return _travel_transition_active


func finish_travel_transition() -> void:
	_travel_transition_active = false
	_travel_transition_timer = 0.0
	if _travel_overlay != null:
		_travel_overlay.visible = false


func reveal_fog_at(
	player_id: int,
	zone_id: Terms.ZoneId,
	world_pos: Vector3,
	radius: float = DEFAULT_REVEAL_RADIUS
) -> void:
	var z_key: int = int(zone_id)
	if not _fog_revealed_cells.has(player_id):
		_fog_revealed_cells[player_id] = {}
	var player_zones: Dictionary = _fog_revealed_cells[player_id] as Dictionary
	if not player_zones.has(z_key):
		player_zones[z_key] = {}
	var cells: Dictionary = player_zones[z_key] as Dictionary

	var min_cx: int = int(floor((world_pos.x - radius) / FOG_CELL_SIZE))
	var max_cx: int = int(floor((world_pos.x + radius) / FOG_CELL_SIZE))
	var min_cz: int = int(floor((world_pos.z - radius) / FOG_CELL_SIZE))
	var max_cz: int = int(floor((world_pos.z + radius) / FOG_CELL_SIZE))
	var rad_sq: float = radius * radius

	for cx: int in range(min_cx, max_cx + 1):
		for cz: int in range(min_cz, max_cz + 1):
			var center_x: float = (float(cx) + 0.5) * FOG_CELL_SIZE
			var center_z: float = (float(cz) + 0.5) * FOG_CELL_SIZE
			var dx: float = center_x - world_pos.x
			var dz: float = center_z - world_pos.z
			if dx * dx + dz * dz <= rad_sq:
				cells[Vector2i(cx, cz)] = true


func is_area_revealed(player_id: int, zone_id: Terms.ZoneId, world_pos: Vector3) -> bool:
	if not _fog_revealed_cells.has(player_id):
		return false
	var player_zones: Dictionary = _fog_revealed_cells[player_id] as Dictionary
	var z_key: int = int(zone_id)
	if not player_zones.has(z_key):
		return false
	var cells: Dictionary = player_zones[z_key] as Dictionary
	var cx: int = int(floor(world_pos.x / FOG_CELL_SIZE))
	var cz: int = int(floor(world_pos.z / FOG_CELL_SIZE))
	return cells.has(Vector2i(cx, cz))


func _sync_player_fog_from_profile(player_id: int) -> void:
	var coop: Node = _get_autoload("CoopSession")
	var profile: Variant = coop.call("get_player", player_id) if coop != null else null
	if profile == null:
		return

	var cur_zone: Terms.ZoneId = int(profile.get("current_zone")) as Terms.ZoneId
	if _zone_manager != null and _zone_manager.player_positions.has(player_id):
		var pos: Vector3 = _zone_manager.player_positions[player_id] as Vector3
		reveal_fog_at(player_id, cur_zone, pos, DEFAULT_REVEAL_RADIUS)
	else:
		# Reveal around current subzone center if known
		var cur_sub: Terms.SubzoneId = int(profile.get("current_subzone")) as Terms.SubzoneId
		var sub_center: Vector3 = _get_subzone_center(cur_sub)
		if sub_center != Vector3.INF:
			reveal_fog_at(player_id, cur_zone, sub_center, DEFAULT_REVEAL_RADIUS)

	var disc_subzones: Array = profile.get("discovered_subzones") as Array
	for sz_val: Variant in disc_subzones:
		var sz: Terms.SubzoneId = int(sz_val) as Terms.SubzoneId
		var c: Vector3 = _get_subzone_center(sz)
		if c != Vector3.INF:
			var z_for_sz: Terms.ZoneId = Terms.ZoneId.MAIN_ZONE if c.z < 20.0 else Terms.ZoneId.SUNLIT_MEADOW
			reveal_fog_at(player_id, z_for_sz, c, DEFAULT_REVEAL_RADIUS)


func _get_subzone_center(subzone_id: Terms.SubzoneId) -> Vector3:
	for reg: Dictionary in _subzone_catalog:
		if int(reg.get("subzone_id", -1)) == int(subzone_id):
			var min_p: Vector3 = reg.get("min_pos", Vector3.ZERO) as Vector3
			var max_p: Vector3 = reg.get("max_pos", Vector3.ZERO) as Vector3
			return (min_p + max_p) * 0.5
	match subzone_id:
		Terms.SubzoneId.SUNLIT_PLAZA:
			return Vector3(-2.0, 0.0, -2.0)
		Terms.SubzoneId.CANAL_TERRACE:
			return Vector3(20.0, 1.4, -4.0)
		Terms.SubzoneId.ADVENTURERS_GATE:
			return Vector3(0.0, 0.0, 14.0)
		Terms.SubzoneId.CARAVAN_CAMP:
			return Vector3(0.0, 0.0, 42.0)
		Terms.SubzoneId.WHISPERING_ORCHARD:
			return Vector3(26.0, 0.0, 56.0)
		Terms.SubzoneId.COLLAPSED_STATUE:
			return Vector3(-24.0, 0.0, 64.0)
		Terms.SubzoneId.MOSSY_HOLLOW_CAVE:
			return Vector3(30.0, 0.0, 82.0)
		Terms.SubzoneId.RIVERSIDE_CAMP:
			return Vector3(-16.0, 0.0, 96.0)
		Terms.SubzoneId.BRIAR_OVERLOOK:
			return Vector3(0.0, 1.4, 90.0)
	return Vector3.INF


func get_visible_secrets(player_id: int, zone_id: Terms.ZoneId) -> Array[Dictionary]:
	# Secrets are NEVER disclosed by approximate previews; only personal discoveries appear!
	var coop: Node = _get_autoload("CoopSession")
	var profile: Variant = coop.call("get_player", player_id) if coop != null else null
	if profile == null:
		return []
	var discovered: Array = profile.get("discovered_secrets") as Array
	var source: Array[Dictionary] = _secret_catalog
	if source.is_empty() and _zone_manager != null:
		source = _zone_manager.secret_markers

	var visible_list: Array[Dictionary] = []
	for sec: Dictionary in source:
		var sec_id: String = str(sec.get("id", ""))
		var sec_zone: Terms.ZoneId = int(sec.get("zone_id", int(Terms.ZoneId.SUNLIT_MEADOW))) as Terms.ZoneId
		if sec_zone == zone_id and (sec_id in discovered):
			visible_list.append(sec.duplicate(true))
	return visible_list


func get_selectable_fast_travel_points(player_id: int) -> Array:
	var coop: Node = _get_autoload("CoopSession")
	var ws: Node = _get_autoload("WorldState")
	if coop == null or ws == null:
		return []
	var profile: Variant = coop.call("get_player", player_id)
	if profile == null:
		return []
	var unlocked: Array = profile.get("discovered_fast_travel") as Array
	var all_points: Array = ws.call("get_all_fast_travel_points") as Array
	var selectable: Array = []
	for pt: Variant in all_points:
		if pt != null and (str(pt.get("id")) in unlocked):
			selectable.append(pt)
	return selectable


func select_fast_travel_destination(point_id: String, move_whole_party: bool = false) -> Dictionary:
	var coop: Node = _get_autoload("CoopSession")
	var ws: Node = _get_autoload("WorldState")
	if coop == null or ws == null:
		return {"success": false, "reason": "missing_autoload"}

	var profile: Variant = coop.call("get_player", _active_player_id)
	if profile == null:
		return {"success": false, "reason": "invalid_player"}

	var unlocked: Array = profile.get("discovered_fast_travel") as Array
	if not (point_id in unlocked):
		return {"success": false, "reason": "undiscovered_wagon"}

	var pt: Variant = ws.call("get_fast_travel_point", point_id)
	if pt == null:
		return {"success": false, "reason": "unknown_point"}

	var target_pos: Vector3 = pt.get("position") as Vector3
	var pt_name: String = str(pt.get("display_name"))

	if _zone_manager != null:
		_zone_manager.fast_travel_to(_active_player_id, point_id, move_whole_party)
	else:
		var z_id: Terms.ZoneId = int(pt.get("zone_id")) as Terms.ZoneId
		var sz_id: Terms.SubzoneId = int(pt.get("subzone_id")) as Terms.SubzoneId
		coop.call("set_player_zone", _active_player_id, z_id, sz_id)

	_sync_player_fog_from_profile(_active_player_id)

	# Trigger themed Caravan Travel Transition overlay
	_travel_transition_active = true
	_travel_transition_timer = 1.4
	_travel_transition_text = "Traveling by Caravan to %s..." % pt_name
	if _travel_overlay != null and _travel_overlay_label != null:
		_travel_overlay_label.text = _travel_transition_text
		_travel_overlay.visible = true

	fast_travel_selected.emit(_active_player_id, point_id, target_pos)
	_refresh_ui()
	return {
		"success": true,
		"point_id": point_id,
		"display_name": pt_name,
		"position": target_pos,
	}


func get_zone_preview_alpha(player_id: int, zone_id: Terms.ZoneId) -> float:
	var coop: Node = _get_autoload("CoopSession")
	var profile: Variant = coop.call("get_player", player_id) if coop != null else null
	if profile == null:
		return 0.35
	var discovered_zones: Array = profile.get("discovered_zones") as Array
	return 1.0 if (zone_id in discovered_zones) else 0.35


func get_player_world_position(player_id: int) -> Vector3:
	if _zone_manager != null and _zone_manager.player_positions.has(player_id):
		return _zone_manager.player_positions[player_id] as Vector3
	var coop: Node = _get_autoload("CoopSession")
	var profile: Variant = coop.call("get_player", player_id) if coop != null else null
	if profile != null:
		var c: Vector3 = _get_subzone_center(int(profile.get("current_subzone")) as Terms.SubzoneId)
		if c != Vector3.INF:
			return c
	return Vector3.ZERO


func get_player_marker_pos(player_id: int) -> Vector2:
	var canvas_size: Vector2 = _map_canvas.size if (_map_canvas != null and _map_canvas.size.x > 10.0) else Vector2(640.0, 480.0)
	var world_pos: Vector3 = get_player_world_position(player_id)
	if _mode == "zone":
		var coop: Node = _get_autoload("CoopSession")
		var profile: Variant = coop.call("get_player", player_id) if coop != null else null
		var cur_zone: Terms.ZoneId = int(profile.get("current_zone")) as Terms.ZoneId if profile != null else Terms.ZoneId.MAIN_ZONE
		var bounds: Rect2 = MAIN_ZONE_RECT if cur_zone == Terms.ZoneId.MAIN_ZONE else MEADOW_ZONE_RECT
		return _project_world_to_canvas(world_pos, bounds, canvas_size)
	# World map zone node centers
	var coop2: Node = _get_autoload("CoopSession")
	var prof2: Variant = coop2.call("get_player", player_id) if coop2 != null else null
	var z2: Terms.ZoneId = int(prof2.get("current_zone")) as Terms.ZoneId if prof2 != null else Terms.ZoneId.MAIN_ZONE
	return _world_map_zone_anchor(z2, canvas_size)


func _project_world_to_canvas(world_pos: Vector3, bounds: Rect2, canvas_size: Vector2) -> Vector2:
	var pad: float = 32.0
	var usable_w: float = maxf(40.0, canvas_size.x - pad * 2.0)
	var usable_h: float = maxf(40.0, canvas_size.y - pad * 2.0)
	var nx: float = clampf((world_pos.x - bounds.position.x) / maxf(1.0, bounds.size.x), 0.0, 1.0)
	var nz: float = clampf((world_pos.z - bounds.position.y) / maxf(1.0, bounds.size.y), 0.0, 1.0)
	return Vector2(pad + nx * usable_w, pad + nz * usable_h)


func _world_map_zone_anchor(zone_id: Terms.ZoneId, canvas_size: Vector2) -> Vector2:
	match zone_id:
		Terms.ZoneId.MAIN_ZONE:
			return Vector2(canvas_size.x * 0.24, canvas_size.y * 0.30)
		Terms.ZoneId.SUNLIT_MEADOW:
			return Vector2(canvas_size.x * 0.42, canvas_size.y * 0.56)
		Terms.ZoneId.WHISPERING_WOODS:
			return Vector2(canvas_size.x * 0.66, canvas_size.y * 0.44)
		Terms.ZoneId.ASHEN_RIDGE:
			return Vector2(canvas_size.x * 0.78, canvas_size.y * 0.25)
		Terms.ZoneId.MISTVALE_COAST:
			return Vector2(canvas_size.x * 0.62, canvas_size.y * 0.78)
	return canvas_size * 0.5


func _refresh_ui() -> void:
	if _title_label == null:
		return

	var coop: Node = _get_autoload("CoopSession")
	var profile: Variant = coop.call("get_player", _active_player_id) if coop != null else null
	var p_name: String = str(profile.get("display_name")) if profile != null else ("Player %d" % (_active_player_id + 1))
	var cur_zone: Terms.ZoneId = int(profile.get("current_zone")) as Terms.ZoneId if profile != null else Terms.ZoneId.MAIN_ZONE

	match _mode:
		"zone":
			_title_label.text = "ZONE MAP — %s" % Terms.zone_name(cur_zone)
		"fast_travel":
			_title_label.text = "WORLD MAP — CARAVAN FAST TRAVEL"
		_:
			_title_label.text = "WORLD MAP"

	var pause_note: String = "Local Pause" if _paused_by_map else "World Live"
	_player_label.text = "%s's Map (%s)" % [p_name, pause_note]

	if _travel_list_box != null:
		for c: Node in _travel_list_box.get_children():
			_travel_list_box.remove_child(c)
			c.queue_free()
		var hdr: Label = Label.new()
		hdr.text = "Discovered Caravan Wagons:" if _mode == "fast_travel" else "Discovered Fast Travel Points:"
		hdr.add_theme_color_override("font_color", COLOR_GOLD)
		_travel_list_box.add_child(hdr)

		var points: Array = get_selectable_fast_travel_points(_active_player_id)
		if points.is_empty():
			var none_lbl: Label = Label.new()
			none_lbl.text = "None discovered yet."
			none_lbl.add_theme_color_override("font_color", COLOR_MUTED)
			_travel_list_box.add_child(none_lbl)
		else:
			for pt: Variant in points:
				var p_id: String = str(pt.get("id"))
				var p_disp: String = str(pt.get("display_name"))
				var z_name: String = Terms.zone_name(int(pt.get("zone_id")) as Terms.ZoneId)
				var btn: Button = Button.new()
				btn.text = "Travel: %s (%s)" % [p_disp, z_name]
				btn.disabled = (_mode != "fast_travel")
				btn.pressed.connect(func() -> void:
					select_fast_travel_destination(p_id, _is_couch_only)
				)
				_travel_list_box.add_child(btn)

	if _legend_label != null:
		var secrets_count: int = get_visible_secrets(_active_player_id, cur_zone).size()
		_legend_label.text = "Red Dot: Current Position\nGold Ring: Quest Area\nFaded Areas: Approximate Preview\nDiscovered Secrets (%s): %d" % [Terms.zone_name(cur_zone), secrets_count]

	if _map_canvas != null:
		_map_canvas.queue_redraw()

	_apply_controller_focus()


func _apply_controller_focus() -> void:
	if not _is_open or not is_inside_tree():
		return
	ControllerUIHelper.apply_focus_visuals_recursive(_main_panel)
	var header_btns: Array[Control] = []
	for b: Button in [_mode_zone_btn, _mode_world_btn, _close_btn]:
		if b != null:
			header_btns.append(b)
	ControllerUIHelper.wire_focus_chain(header_btns, ControllerUIHelper.should_wrap_focus(), false)
	if _mode == "fast_travel" and _travel_list_box != null:
		var travel_focus: Control = ControllerUIHelper.grab_first_focus(_travel_list_box)
		if travel_focus != null:
			return
	if _mode == "world" and _mode_world_btn != null:
		_mode_world_btn.grab_focus()
		(func() -> void:
			if is_instance_valid(_mode_world_btn) and _mode_world_btn.is_inside_tree() and _mode_world_btn.is_visible_in_tree():
				_mode_world_btn.grab_focus()
		).call_deferred()
	elif _mode_zone_btn != null:
		_mode_zone_btn.grab_focus()
		(func() -> void:
			if is_instance_valid(_mode_zone_btn) and _mode_zone_btn.is_inside_tree() and _mode_zone_btn.is_visible_in_tree():
				_mode_zone_btn.grab_focus()
		).call_deferred()


func _draw_map_canvas(canvas: Control) -> void:
	var rect: Rect2 = Rect2(Vector2.ZERO, canvas.size)
	canvas.draw_rect(rect, Color(0.11, 0.13, 0.10, 1.0))

	if _mode == "zone":
		_draw_zone_map(canvas)
	else:
		_draw_world_map(canvas)

	# Red dot representing current position
	var marker_pos: Vector2 = get_player_marker_pos(_active_player_id)
	canvas.draw_circle(marker_pos, 7.5, Color(0.1, 0.05, 0.05, 0.9))
	canvas.draw_circle(marker_pos, 5.5, COLOR_RED_DOT)


func _draw_zone_map(canvas: Control) -> void:
	var coop: Node = _get_autoload("CoopSession")
	var profile: Variant = coop.call("get_player", _active_player_id) if coop != null else null
	var cur_zone: Terms.ZoneId = int(profile.get("current_zone")) as Terms.ZoneId if profile != null else Terms.ZoneId.MAIN_ZONE
	var bounds: Rect2 = MAIN_ZONE_RECT if cur_zone == Terms.ZoneId.MAIN_ZONE else MEADOW_ZONE_RECT
	var disc_subzones: Array = profile.get("discovered_subzones") as Array if profile != null else []

	# Faded approximate preview terrain & road
	if cur_zone == Terms.ZoneId.SUNLIT_MEADOW:
		var road_a: Vector2 = _project_world_to_canvas(Vector3(0.0, 0.0, 22.0), bounds, canvas.size)
		var road_b: Vector2 = _project_world_to_canvas(Vector3(0.0, 0.0, 88.0), bounds, canvas.size)
		canvas.draw_line(road_a, road_b, Color(0.68, 0.56, 0.40, 0.45), 6.0)
	else:
		var plaza_c: Vector2 = _project_world_to_canvas(Vector3(0.0, 0.0, -4.0), bounds, canvas.size)
		canvas.draw_circle(plaza_c, 28.0, Color(0.76, 0.65, 0.50, 0.45))

	# Draw Subzones (full opacity if discovered, faded approximate preview if unexplored)
	for reg: Dictionary in _subzone_catalog:
		if int(reg.get("zone_id", -1)) != int(cur_zone):
			continue
		var sz_id: Terms.SubzoneId = int(reg.get("subzone_id", 0)) as Terms.SubzoneId
		var min_p: Vector3 = reg.get("min_pos", Vector3.ZERO) as Vector3
		var max_p: Vector3 = reg.get("max_pos", Vector3.ZERO) as Vector3
		var p_tl: Vector2 = _project_world_to_canvas(min_p, bounds, canvas.size)
		var p_br: Vector2 = _project_world_to_canvas(max_p, bounds, canvas.size)
		var sz_rect: Rect2 = Rect2(p_tl, p_br - p_tl)
		var is_disc: bool = sz_id in disc_subzones
		var fill_col: Color = Color(0.32, 0.54, 0.30, 0.65) if is_disc else Color(0.24, 0.28, 0.24, 0.25)
		var line_col: Color = Color(0.84, 0.72, 0.38, 0.90) if is_disc else Color(0.55, 0.55, 0.50, 0.35)
		canvas.draw_rect(sz_rect, fill_col, true)
		canvas.draw_rect(sz_rect, line_col, false, 2.0)

	# General Quest Objective Highlight Circles (when Show Quest Markers is enabled)
	var sm: Node = _get_autoload("SettingsManager")
	var show_q: bool = bool(sm.get("show_quest_markers")) if sm != null else true
	if show_q and _quest_manager != null:
		for hint: Dictionary in _quest_manager.get_active_quest_hint_areas():
			if int(hint.get("zone_id", -1)) != int(cur_zone):
				continue
			var h_center: Vector2 = _project_world_to_canvas(hint.get("center", Vector3.ZERO) as Vector3, bounds, canvas.size)
			var h_rad: float = float(hint.get("radius", 12.0)) * (canvas.size.x / maxf(1.0, bounds.size.x))
			canvas.draw_circle(h_center, maxf(14.0, h_rad), COLOR_QUEST_CIRCLE)

	# Only personally discovered secrets appear on the map!
	for sec: Dictionary in get_visible_secrets(_active_player_id, cur_zone):
		var s_pos: Vector2 = _project_world_to_canvas(sec.get("position", Vector3.ZERO) as Vector3, bounds, canvas.size)
		canvas.draw_circle(s_pos, 6.0, Color(0.76, 0.62, 0.98, 1.0))


func _draw_world_map(canvas: Control) -> void:
	var zones: Array[Terms.ZoneId] = [
		Terms.ZoneId.MAIN_ZONE,
		Terms.ZoneId.SUNLIT_MEADOW,
		Terms.ZoneId.WHISPERING_WOODS,
		Terms.ZoneId.ASHEN_RIDGE,
		Terms.ZoneId.MISTVALE_COAST,
	]
	var links: Array[Array] = [
		[Terms.ZoneId.MAIN_ZONE, Terms.ZoneId.SUNLIT_MEADOW],
		[Terms.ZoneId.SUNLIT_MEADOW, Terms.ZoneId.WHISPERING_WOODS],
		[Terms.ZoneId.WHISPERING_WOODS, Terms.ZoneId.ASHEN_RIDGE],
		[Terms.ZoneId.SUNLIT_MEADOW, Terms.ZoneId.MISTVALE_COAST],
	]
	for pair: Array in links:
		var a: Vector2 = _world_map_zone_anchor(pair[0] as Terms.ZoneId, canvas.size)
		var b: Vector2 = _world_map_zone_anchor(pair[1] as Terms.ZoneId, canvas.size)
		var alpha: float = minf(get_zone_preview_alpha(_active_player_id, pair[0] as Terms.ZoneId), get_zone_preview_alpha(_active_player_id, pair[1] as Terms.ZoneId))
		canvas.draw_line(a, b, Color(0.78, 0.66, 0.44, alpha), 3.0)

	for z: Terms.ZoneId in zones:
		var anchor: Vector2 = _world_map_zone_anchor(z, canvas.size)
		var alpha: float = get_zone_preview_alpha(_active_player_id, z)
		var col: Color = Color(0.36, 0.66, 0.34, alpha) if z != Terms.ZoneId.MAIN_ZONE else Color(0.84, 0.68, 0.34, alpha)
		canvas.draw_circle(anchor, 22.0, col)
		canvas.draw_arc(anchor, 24.0, 0.0, TAU, 24, Color(0.96, 0.91, 0.80, alpha), 2.0)


func _build_ui() -> void:
	if _root != null:
		return

	_root = Control.new()
	_root.name = "MapRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var backdrop: ColorRect = ColorRect.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = COLOR_BACKDROP
	_root.add_child(backdrop)

	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 22)
	_root.add_child(margin)

	_main_panel = PanelContainer.new()
	_main_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_main_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_main_panel.add_theme_stylebox_override("panel", _make_box(COLOR_PANEL_BG, COLOR_BORDER, 10, 2, 14))
	margin.add_child(_main_panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	_main_panel.add_child(vbox)

	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	vbox.add_child(header)

	_title_label = Label.new()
	_title_label.text = "ZONE MAP"
	_title_label.add_theme_color_override("font_color", COLOR_GOLD)
	_title_label.add_theme_font_size_override("font_size", 22)
	header.add_child(_title_label)

	_player_label = Label.new()
	_player_label.add_theme_color_override("font_color", COLOR_CREAM)
	_player_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_player_label)

	_mode_zone_btn = Button.new()
	_mode_zone_btn.text = "Zone Map"
	_mode_zone_btn.pressed.connect(func() -> void: switch_mode("zone"))
	header.add_child(_mode_zone_btn)

	_mode_world_btn = Button.new()
	_mode_world_btn.text = "World Map"
	_mode_world_btn.pressed.connect(func() -> void: switch_mode("world"))
	header.add_child(_mode_world_btn)

	_close_btn = Button.new()
	_close_btn.text = "Close"
	_close_btn.pressed.connect(close_map)
	header.add_child(_close_btn)

	var body: HBoxContainer = HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	vbox.add_child(body)

	var canvas_frame: PanelContainer = PanelContainer.new()
	canvas_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	canvas_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	canvas_frame.add_theme_stylebox_override("panel", _make_box(Color(0.09, 0.10, 0.08, 1.0), COLOR_BORDER, 6, 1, 4))
	body.add_child(canvas_frame)

	var mc: MapCanvas = MapCanvas.new()
	mc.owner_ui = self
	mc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	canvas_frame.add_child(mc)
	_map_canvas = mc

	var sidebar_panel: PanelContainer = PanelContainer.new()
	sidebar_panel.custom_minimum_size = Vector2(270.0, 0.0)
	sidebar_panel.add_theme_stylebox_override("panel", _make_box(Color(0.18, 0.14, 0.10, 0.94), COLOR_BORDER, 8, 1, 12))
	body.add_child(sidebar_panel)

	_sidebar_box = VBoxContainer.new()
	_sidebar_box.add_theme_constant_override("separation", 12)
	sidebar_panel.add_child(_sidebar_box)

	_legend_label = Label.new()
	_legend_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_legend_label.add_theme_color_override("font_color", COLOR_CREAM)
	_sidebar_box.add_child(_legend_label)

	_travel_list_box = VBoxContainer.new()
	_travel_list_box.add_theme_constant_override("separation", 6)
	_sidebar_box.add_child(_travel_list_box)

	_prompt_bar = ControllerUIHelper.build_prompt_bar([
		{"action": "ui_nav", "label": "Navigate"},
		{"action": "ui_accept", "label": "Select / Travel"},
		{"action": "ui_tabs", "label": "Zone / World"},
		{"action": "ui_cancel", "label": "Close"},
	])
	vbox.add_child(_prompt_bar)

	# Caravan Travel Transition Overlay
	_travel_overlay = PanelContainer.new()
	_travel_overlay.visible = false
	_travel_overlay.set_anchors_preset(Control.PRESET_CENTER)
	_travel_overlay.custom_minimum_size = Vector2(420.0, 96.0)
	_travel_overlay.add_theme_stylebox_override("panel", _make_box(Color(0.12, 0.09, 0.06, 0.98), COLOR_GOLD, 12, 2, 18))
	_root.add_child(_travel_overlay)

	_travel_overlay_label = Label.new()
	_travel_overlay_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_travel_overlay_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_travel_overlay_label.add_theme_color_override("font_color", COLOR_GOLD)
	_travel_overlay_label.add_theme_font_size_override("font_size", 20)
	_travel_overlay.add_child(_travel_overlay_label)


func _make_box(bg: Color, border: Color, radius: int, border_w: int, pad: int) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	return sb
