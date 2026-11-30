extends SceneTree
## Standalone headless test suite for CouchCameraRig, DamageNumber, GameHUD,
## and AudioManager. Run with:
## Godot --headless --path . --script res://tests/test_camera.gd

var _failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run_tests")


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)
		printerr("ASSERTION FAILED: " + msg)


func _assert_near(a: float, b: float, eps: float, msg: String) -> void:
	if absf(a - b) > eps:
		_failures.append("%s (got %.4f, expected %.4f ± %.4f)" % [msg, a, b, eps])
		printerr("ASSERTION FAILED: %s (got %.4f, expected %.4f)" % [msg, a, b])


func _assert_fixed_angle(cam: Camera3D, label: String) -> void:
	var rot: Vector3 = cam.rotation_degrees
	_assert_near(rot.x, -42.0, 0.05, label + " pitch == -42 deg")
	_assert_near(rot.y, 45.0, 0.05, label + " yaw == 45 deg")
	_assert_near(rot.z, 0.0, 0.05, label + " roll == 0 deg")


func _step_rig(rig: Control, steps: int, dt: float = 0.05) -> void:
	for _i: int in range(steps):
		rig.call("update_camera", dt)


func _run_tests() -> void:
	var coop_session: Node = root.get_node("CoopSession")
	var world_state: Node = root.get_node("WorldState")
	var settings_mgr: Node = root.get_node("SettingsManager")
	var event_bus: Node = root.get_node("EventBus")

	var rig_script: GDScript = load("res://scripts/camera_ui/couch_camera_rig.gd") as GDScript
	var hud_script: GDScript = load("res://scripts/camera_ui/hud.gd") as GDScript
	var audio_script: GDScript = load("res://scripts/camera_ui/audio_manager.gd") as GDScript

	coop_session.call("reset_default_couch_session")
	world_state.call("reset_state")
	settings_mgr.call("reset_to_defaults")

	var world_root: Node3D = Node3D.new()
	world_root.name = "TestWorld"
	root.add_child(world_root)

	var shared_world: World3D = World3D.new()

	var p1: Node3D = Node3D.new()
	p1.name = "P1"
	p1.position = Vector3(-2.0, 0.0, 0.0)
	world_root.add_child(p1)

	var p2: Node3D = Node3D.new()
	p2.name = "P2"
	p2.position = Vector3(2.0, 0.0, 0.0)
	world_root.add_child(p2)

	var rig: Control = rig_script.new() as Control
	root.add_child(rig)
	rig.call("set_world_3d", shared_world)
	var targets: Array[Node3D] = [p1, p2]
	rig.call("set_tracked_targets", targets)
	rig.call("snap_to_targets")

	var vp_a: SubViewport = rig.get("viewport_a") as SubViewport
	var vp_b: SubViewport = rig.get("viewport_b") as SubViewport
	var cont_a: SubViewportContainer = rig.get("container_a") as SubViewportContainer
	var cont_b: SubViewportContainer = rig.get("container_b") as SubViewportContainer
	var cam_a: Camera3D = rig.get("camera_a") as Camera3D
	var cam_b: Camera3D = rig.get("camera_b") as Camera3D

	# 1. Shared mode on start when distance = 4.0m
	_assert(vp_a.world_3d == shared_world, "viewport_a shares main World3D")
	_assert(vp_b.world_3d == shared_world, "viewport_b shares main World3D")
	_assert(cont_a.stretch, "container_a has stretch enabled")
	_assert(cont_b.stretch, "container_b has stretch enabled")
	_assert(not bool(rig.get("is_split")), "Starts in SHARED mode at 4.0m")
	_assert_near(float(rig.get("split_blend")), 0.0, 0.01, "split_blend starts at 0.0")
	_assert(vp_b.render_target_update_mode == SubViewport.UPDATE_DISABLED, "viewport_b disabled when merged")
	_assert_fixed_angle(cam_a, "Shared CameraA")
	_assert_fixed_angle(cam_b, "Shared CameraB")

	# 2. Auto-zoom increases smoothly from 2m to 12m while staying shared
	p1.position = Vector3(-1.0, 0.0, 0.0)
	p2.position = Vector3(1.0, 0.0, 0.0)
	_step_rig(rig, 60, 0.05)
	_assert(not bool(rig.get("is_split")), "Still SHARED at 2m")
	var dist_at_2m: float = float(rig.get("current_distance"))

	p1.position = Vector3(-6.0, 0.0, 0.0)
	p2.position = Vector3(6.0, 0.0, 0.0)
	_step_rig(rig, 60, 0.05)
	_assert(not bool(rig.get("is_split")), "Still SHARED at 12m (< 14.5m)")
	var dist_at_12m: float = float(rig.get("current_distance"))
	_assert(dist_at_12m > dist_at_2m + 3.0, "Auto-zoom increases distance from 2m to 12m")
	_assert(dist_at_2m >= 16.5 - 0.1, "Distance at 2m >= MIN_DIST")
	_assert(dist_at_12m <= 25.0 + 0.1, "Distance at 12m <= MAX_DIST")
	_assert_fixed_angle(cam_a, "Auto-zoom CameraA")

	# Shared projection test
	var shared_proj_p1: Dictionary = rig.call("project_world_to_screen", p1.global_position, 0) as Dictionary
	_assert(bool(shared_proj_p1.get("visible", false)), "P1 visible in shared projection")

	# 3. Separating beyond SPLIT_DISTANCE (18m) transitions to SPLIT mode
	p1.position = Vector3(-9.0, 0.0, 0.0)
	p2.position = Vector3(9.0, 0.0, 0.0)
	_step_rig(rig, 80, 0.05)
	_assert(bool(rig.get("is_split")), "Enters SPLIT mode at 18m")
	_assert_near(float(rig.get("split_blend")), 1.0, 0.02, "split_blend reaches 1.0")
	_assert(vp_b.render_target_update_mode == SubViewport.UPDATE_ALWAYS, "viewport_b enabled in split mode")
	_assert(cont_b.visible, "container_b visible in split mode")
	_assert_near((rig.get("focus_a") as Vector3).x, p1.position.x, 0.1, "CameraA tracks P1 in split mode")
	_assert_near((rig.get("focus_b") as Vector3).x, p2.position.x, 0.1, "CameraB tracks P2 in split mode")
	_assert_fixed_angle(cam_a, "Split CameraA")
	_assert_fixed_angle(cam_b, "Split CameraB")

	var split_proj_p1: Dictionary = rig.call("project_world_to_screen", p1.global_position, 0) as Dictionary
	var split_proj_p2: Dictionary = rig.call("project_world_to_screen", p2.global_position, 1) as Dictionary
	_assert(bool(split_proj_p1.get("visible", false)), "P1 visible in left split half")
	_assert(bool(split_proj_p2.get("visible", false)), "P2 visible in right split half")
	var p1_screen: Vector2 = split_proj_p1.get("screen_pos", Vector2.ZERO) as Vector2
	var p2_screen: Vector2 = split_proj_p2.get("screen_pos", Vector2.ZERO) as Vector2
	_assert(p1_screen.x < 640.0, "P1 projects into left viewport half")
	_assert(p2_screen.x >= 640.0, "P2 projects into right viewport half")

	# 4. Hysteresis check: 13m stays in SPLIT mode
	p1.position = Vector3(-6.5, 0.0, 0.0)
	p2.position = Vector3(6.5, 0.0, 0.0)
	_step_rig(rig, 40, 0.05)
	_assert(bool(rig.get("is_split")), "Hysteresis keeps SPLIT mode at 13m (between 11.5m and 14.5m)")
	_assert(vp_b.render_target_update_mode == SubViewport.UPDATE_ALWAYS, "viewport_b stays active in hysteresis band")

	# 5. Regrouping within MERGE_DISTANCE (8m) merges back to SHARED mode
	p1.position = Vector3(-4.0, 0.0, 0.0)
	p2.position = Vector3(4.0, 0.0, 0.0)
	_step_rig(rig, 80, 0.05)
	_assert(not bool(rig.get("is_split")), "Merges back to SHARED mode at 8m")
	_assert_near(float(rig.get("split_blend")), 0.0, 0.01, "split_blend settles back to 0.0")
	_assert(vp_b.render_target_update_mode == SubViewport.UPDATE_DISABLED, "viewport_b disabled after merge")

	# 6. Camera shake signal respects SettingsManager and keeps fixed rotation
	event_bus.emit_signal("camera_shake_requested", 0.5, 0.2)
	rig.call("update_camera", 0.016)
	_assert_fixed_angle(cam_a, "Shaking CameraA preserves fixed angle")

	# 6b. adjust_solo_zoom works in solo mode, clamps within SOLO_MIN_DIST..SOLO_MAX_DIST, and is ignored in couch co-op
	var couch_zoom_before: float = float(rig.call("get_solo_zoom"))
	rig.call("adjust_solo_zoom", -2.0)
	_assert_near(float(rig.call("get_solo_zoom")), couch_zoom_before, 0.01, "adjust_solo_zoom ignored in 2P couch co-op")
	var solo_targets: Array[Node3D] = [p1]
	rig.call("set_tracked_targets", solo_targets)
	rig.call("snap_to_targets")
	var solo_start: float = float(rig.call("get_solo_zoom"))
	rig.call("adjust_solo_zoom", -2.0)
	_assert_near(float(rig.call("get_solo_zoom")), solo_start - 2.0, 0.01, "adjust_solo_zoom zooms in during solo play")
	rig.call("adjust_solo_zoom", -999.0)
	_assert_near(float(rig.call("get_solo_zoom")), float(rig_script.get("SOLO_MIN_DIST")), 0.01, "adjust_solo_zoom clamps at SOLO_MIN_DIST")
	rig.call("adjust_solo_zoom", 999.0)
	_assert_near(float(rig.call("get_solo_zoom")), float(rig_script.get("SOLO_MAX_DIST")), 0.01, "adjust_solo_zoom clamps at SOLO_MAX_DIST")
	rig.call("clear_solo_zoom_override")
	rig.call("set_tracked_targets", targets)
	rig.call("snap_to_targets")

	# 7. GameHUD + DamageNumber + AudioManager headless lifecycle
	var hud: CanvasLayer = hud_script.new() as CanvasLayer
	root.add_child(hud)
	hud.call("set_camera_rig", rig)

	var audio: Node = audio_script.new() as Node
	root.add_child(audio)
	_assert(bool(audio.call("is_headless_audio_disabled")), "AudioManager disables audio stream pushing in headless mode")

	# Test DamageNumber filtering modes
	settings_mgr.call("set_damage_numbers_mode", Terms.DamageNumberMode.OFF)
	var pkt: CombatTypes.DamagePacket = CombatTypes.DamagePacket.new()
	pkt.attacker_id = 0
	pkt.attacker_team = Terms.Team.PLAYERS
	var res_norm: CombatTypes.DamageResult = CombatTypes.DamageResult.new()
	res_norm.final_amount = 18.0
	res_norm.was_crit = false
	res_norm.hit_position = p1.global_position + Vector3(0.0, 1.0, 0.0)
	var popup_off: Variant = hud.call("spawn_damage_number_from_result", res_norm, res_norm.hit_position, 0)
	_assert(popup_off == null, "DamageNumber suppressed when mode is OFF")

	settings_mgr.call("set_damage_numbers_mode", Terms.DamageNumberMode.CRITS_ONLY)
	var popup_non_crit: Variant = hud.call("spawn_damage_number_from_result", res_norm, res_norm.hit_position, 0)
	_assert(popup_non_crit == null, "Non-crit DamageNumber suppressed when mode is CRITS_ONLY")

	var res_crit: CombatTypes.DamageResult = CombatTypes.DamageResult.new()
	res_crit.final_amount = 42.0
	res_crit.was_crit = true
	res_crit.damage_type = Terms.DamageType.FIRE
	res_crit.hit_position = p1.global_position + Vector3(0.0, 1.0, 0.0)
	var popup_crit: Variant = hud.call("spawn_damage_number_from_result", res_crit, res_crit.hit_position, 0)
	_assert(popup_crit != null, "Crit DamageNumber shown when mode is CRITS_ONLY")

	settings_mgr.call("set_damage_numbers_mode", Terms.DamageNumberMode.ALL)
	event_bus.emit_signal("damage_dealt", 100, pkt, res_norm)
	event_bus.emit_signal("healing_applied", 0, 20.0, 1, p2.global_position)
	var syn: CombatTypes.SynergyDef = CombatTypes.find_synergy("flame_arc", "gale_gust", true)
	var syn_players: Array[int] = [0, 1]
	event_bus.emit_signal("synergy_triggered", syn, syn_players, p1.global_position)
	event_bus.emit_signal("popup_dialogue_requested", "elder_bram", "Elder Bram", "Welcome to Sunlit Plaza!", p1.global_position + Vector3(2.0, 0.0, 0.0))
	event_bus.emit_signal("objective_updated", "clear_briar_overlook", "Clear Briar Overlook", 3, 3, true)
	event_bus.emit_signal("fast_travel_unlocked", 0, "meadow_caravan_camp", "Caravan Camp")
	event_bus.emit_signal("player_zone_changed", 0, Terms.ZoneId.SUNLIT_MEADOW, Terms.SubzoneId.CARAVAN_CAMP)
	event_bus.emit_signal("time_of_day_changed", 21.5)
	event_bus.emit_signal("time_fast_forward_toggled", true, 12.0)
	event_bus.emit_signal("pause_toggled", true, 0)
	event_bus.emit_signal("pause_toggled", false, 0)

	var sfx_ids: Array[String] = ["sword_swing", "hit", "crit", "parry", "dodge", "potion", "synergy", "revive", "chest"]
	for sfx_id: String in sfx_ids:
		event_bus.emit_signal("sfx_requested", sfx_id, p1.global_position)

	_assert(int(audio.call("get_current_zone")) == Terms.ZoneId.SUNLIT_MEADOW, "AudioManager tracks zone change")

	hud._process(0.016)
	audio._process(0.016)

	# Cleanup
	audio.free()
	hud.free()
	rig.free()
	world_root.free()

	if _failures.is_empty():
		print("TEST_CAMERA_PASS")
		quit(0)
	else:
		printerr("TEST_CAMERA_FAIL (%d failures)" % _failures.size())
		quit(1)
