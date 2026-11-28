extends SceneTree
## Headless verification suite for 1-4P CouchCameraRig, upgraded GameHUD, and
## complete SettingsUI. Run via:
## Godot --headless --path . --script res://tests/test_settings_4p_camera.gd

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
	var settings_ui_script: GDScript = load("res://scripts/ui/settings_ui.gd") as GDScript

	coop_session.call("reset_default_couch_session")
	world_state.call("reset_state")
	settings_mgr.call("reset_to_defaults")

	# =========================================================
	# 1. CouchCameraRig: 1P, 2P, 3P, 4P
	# =========================================================
	var world_root: Node3D = Node3D.new()
	world_root.name = "TestWorld4P"
	root.add_child(world_root)
	var shared_world: World3D = World3D.new()

	var nodes: Array[Node3D] = []
	for i: int in range(4):
		var p: Node3D = Node3D.new()
		p.name = "Player%d" % (i + 1)
		world_root.add_child(p)
		nodes.append(p)

	var rig: Control = rig_script.new() as Control
	root.add_child(rig)
	rig.call("set_world_3d", shared_world)

	var vp_a: SubViewport = rig.get("viewport_a") as SubViewport
	var vp_b: SubViewport = rig.get("viewport_b") as SubViewport
	var vp_c: SubViewport = rig.get("viewport_c") as SubViewport
	var vp_d: SubViewport = rig.get("viewport_d") as SubViewport
	var cam_a: Camera3D = rig.get("camera_a") as Camera3D
	var cam_b: Camera3D = rig.get("camera_b") as Camera3D
	var cam_c: Camera3D = rig.get("camera_c") as Camera3D
	var cam_d: Camera3D = rig.get("camera_d") as Camera3D

	_assert(vp_a.world_3d == shared_world and vp_b.world_3d == shared_world and vp_c.world_3d == shared_world and vp_d.world_3d == shared_world, "All 4 viewports share main World3D")

	# 1P Solo Zoom
	coop_session.call("set_couch_player_count", 1)
	nodes[0].position = Vector3.ZERO
	var targets_1p: Array[Node3D] = [nodes[0]]
	rig.call("set_tracked_targets", targets_1p)
	rig.call("snap_to_targets")
	_assert(not bool(rig.get("is_split")), "1P never splits")
	_assert(vp_a.render_target_update_mode == SubViewport.UPDATE_ALWAYS, "1P viewport_a active")
	_assert(vp_b.render_target_update_mode == SubViewport.UPDATE_DISABLED and vp_c.render_target_update_mode == SubViewport.UPDATE_DISABLED and vp_d.render_target_update_mode == SubViewport.UPDATE_DISABLED, "1P inactive viewports disabled")
	rig.call("set_solo_zoom", 13.5)
	_step_rig(rig, 60, 0.05)
	_assert_near(float(rig.get("current_distance")), 13.5, 0.2, "1P solo zoom adjusts camera distance")
	rig.call("set_solo_zoom", 24.0)
	_step_rig(rig, 60, 0.05)
	_assert_near(float(rig.get("current_distance")), 24.0, 0.2, "1P solo zoom zooms out")
	_assert_fixed_angle(cam_a, "1P CameraA")

	# 2P Split & Merge (solo zoom ignored)
	coop_session.call("set_couch_player_count", 2)
	nodes[0].position = Vector3(-1.5, 0.0, 0.0)
	nodes[1].position = Vector3(1.5, 0.0, 0.0)
	var targets_2p: Array[Node3D] = [nodes[0], nodes[1]]
	rig.call("set_tracked_targets", targets_2p)
	rig.call("snap_to_targets")
	_assert(not bool(rig.get("is_split")), "2P starts shared at 3m")
	_assert(float(rig.get("current_distance")) < 20.0, "2P ignores 1P solo zoom (24m) and auto-zooms")
	nodes[0].position = Vector3(-10.0, 0.0, 0.0)
	nodes[1].position = Vector3(10.0, 0.0, 0.0)
	_step_rig(rig, 70, 0.05)
	_assert(bool(rig.get("is_split")), "2P splits beyond 14.5m")
	_assert(vp_a.render_target_update_mode == SubViewport.UPDATE_ALWAYS and vp_b.render_target_update_mode == SubViewport.UPDATE_ALWAYS, "2P A and B active")
	_assert(vp_c.render_target_update_mode == SubViewport.UPDATE_DISABLED and vp_d.render_target_update_mode == SubViewport.UPDATE_DISABLED, "2P C and D disabled")
	nodes[0].position = Vector3(-2.0, 0.0, 0.0)
	nodes[1].position = Vector3(2.0, 0.0, 0.0)
	_step_rig(rig, 70, 0.05)
	_assert(not bool(rig.get("is_split")), "2P merges back below 11.5m")

	# 3P Split & Merge
	coop_session.call("set_couch_player_count", 3)
	nodes[0].position = Vector3(-2.0, 0.0, -2.0)
	nodes[1].position = Vector3(2.0, 0.0, -2.0)
	nodes[2].position = Vector3(0.0, 0.0, 2.0)
	var targets_3p: Array[Node3D] = [nodes[0], nodes[1], nodes[2]]
	rig.call("set_tracked_targets", targets_3p)
	rig.call("snap_to_targets")
	_assert(not bool(rig.get("is_split")), "3P starts shared when close")
	_assert(vp_b.render_target_update_mode == SubViewport.UPDATE_DISABLED and vp_c.render_target_update_mode == SubViewport.UPDATE_DISABLED and vp_d.render_target_update_mode == SubViewport.UPDATE_DISABLED, "3P shared disables B/C/D")

	nodes[0].position = Vector3(-12.0, 0.0, -8.0)
	nodes[1].position = Vector3(12.0, 0.0, -8.0)
	nodes[2].position = Vector3(0.0, 0.0, 12.0)
	_step_rig(rig, 80, 0.05)
	_assert(bool(rig.get("is_split")), "3P splits when pairwise distance > 14.5m")
	_assert(vp_a.render_target_update_mode == SubViewport.UPDATE_ALWAYS and vp_b.render_target_update_mode == SubViewport.UPDATE_ALWAYS and vp_c.render_target_update_mode == SubViewport.UPDATE_ALWAYS, "3P split enables A/B/C")
	_assert(vp_d.render_target_update_mode == SubViewport.UPDATE_DISABLED, "3P split keeps D disabled")
	var p3_panel: Control = rig.get_node("ThreePlayerPartyPanel") as Control
	_assert(p3_panel != null and p3_panel.visible, "3P split displays shared party radar panel")
	_assert_fixed_angle(cam_a, "3P CameraA")
	_assert_fixed_angle(cam_b, "3P CameraB")
	_assert_fixed_angle(cam_c, "3P CameraC")

	var proj_3p_p3: Dictionary = rig.call("project_world_to_screen", nodes[2].global_position, 2) as Dictionary
	_assert(bool(proj_3p_p3.get("visible", false)), "3P P3 projects visibly")
	var p3_scr: Vector2 = proj_3p_p3.get("screen_pos", Vector2.ZERO) as Vector2
	_assert(p3_scr.x < 640.0 and p3_scr.y >= 360.0, "3P P3 projects into bottom-left quadrant")

	nodes[0].position = Vector3(-2.0, 0.0, -1.0)
	nodes[1].position = Vector3(2.0, 0.0, -1.0)
	nodes[2].position = Vector3(0.0, 0.0, 2.0)
	_step_rig(rig, 80, 0.05)
	_assert(not bool(rig.get("is_split")), "3P merges when regrouped")
	_assert(vp_c.render_target_update_mode == SubViewport.UPDATE_DISABLED, "3P merge disables viewport_c")

	# 4P Split & Merge
	coop_session.call("set_couch_player_count", 4)
	nodes[0].position = Vector3(-2.0, 0.0, -2.0)
	nodes[1].position = Vector3(2.0, 0.0, -2.0)
	nodes[2].position = Vector3(-2.0, 0.0, 2.0)
	nodes[3].position = Vector3(2.0, 0.0, 2.0)
	var targets_4p: Array[Node3D] = [nodes[0], nodes[1], nodes[2], nodes[3]]
	rig.call("set_tracked_targets", targets_4p)
	rig.call("snap_to_targets")
	_assert(not bool(rig.get("is_split")), "4P starts shared when grouped")
	_assert(int(rig.call("get_active_viewport_count")) == 1, "4P shared has 1 active viewport")

	nodes[0].position = Vector3(-12.0, 0.0, -12.0)
	nodes[1].position = Vector3(12.0, 0.0, -12.0)
	nodes[2].position = Vector3(-12.0, 0.0, 12.0)
	nodes[3].position = Vector3(12.0, 0.0, 12.0)
	_step_rig(rig, 80, 0.05)
	_assert(bool(rig.get("is_split")), "4P splits into 4 quadrants")
	_assert(int(rig.call("get_active_viewport_count")) == 4, "4P split activates all 4 viewports")
	_assert_fixed_angle(cam_a, "4P CameraA")
	_assert_fixed_angle(cam_b, "4P CameraB")
	_assert_fixed_angle(cam_c, "4P CameraC")
	_assert_fixed_angle(cam_d, "4P CameraD")

	var q1: Vector2 = (rig.call("project_world_to_screen", nodes[0].global_position, 0) as Dictionary).get("screen_pos", Vector2.ZERO) as Vector2
	var q2: Vector2 = (rig.call("project_world_to_screen", nodes[1].global_position, 1) as Dictionary).get("screen_pos", Vector2.ZERO) as Vector2
	var q3: Vector2 = (rig.call("project_world_to_screen", nodes[2].global_position, 2) as Dictionary).get("screen_pos", Vector2.ZERO) as Vector2
	var q4: Vector2 = (rig.call("project_world_to_screen", nodes[3].global_position, 3) as Dictionary).get("screen_pos", Vector2.ZERO) as Vector2
	_assert(q1.x < 640.0 and q1.y < 360.0, "4P P1 projects in top-left quadrant")
	_assert(q2.x >= 640.0 and q2.y < 360.0, "4P P2 projects in top-right quadrant")
	_assert(q3.x < 640.0 and q3.y >= 360.0, "4P P3 projects in bottom-left quadrant")
	_assert(q4.x >= 640.0 and q4.y >= 360.0, "4P P4 projects in bottom-right quadrant")

	nodes[0].position = Vector3(-1.5, 0.0, -1.5)
	nodes[1].position = Vector3(1.5, 0.0, -1.5)
	nodes[2].position = Vector3(-1.5, 0.0, 1.5)
	nodes[3].position = Vector3(1.5, 0.0, 1.5)
	_step_rig(rig, 80, 0.05)
	_assert(not bool(rig.get("is_split")), "4P merges cleanly back to shared")
	_assert(int(rig.call("get_active_viewport_count")) == 1, "4P merge disables B/C/D viewports")

	# =========================================================
	# 2. SettingsUI: 5 Tabs, Live Preview, Difficulty Lock, Confirmed Reset
	# =========================================================
	var settings_ui: CanvasLayer = settings_ui_script.new() as CanvasLayer
	root.add_child(settings_ui)

	var tabs: Array = settings_ui.call("get_tab_names") as Array
	_assert(tabs.size() == 5, "SettingsUI has 5 categories")
	_assert(tabs[0] == "Graphics" and tabs[1] == "Audio" and tabs[2] == "Controls" and tabs[3] == "Gameplay" and tabs[4] == "Accessibility", "Exact 5 official category names")

	settings_ui.call("open_settings", "Gameplay")
	_assert(bool(settings_ui.call("is_open")) and str(settings_ui.call("get_active_tab")) == "Gameplay", "SettingsUI opens on requested tab")

	# Difficulty lock outside Main Zone
	var p0_prof: RefCounted = coop_session.call("get_player", 0) as RefCounted
	p0_prof.set("current_zone", Terms.ZoneId.MAIN_ZONE)
	settings_ui.call("refresh_from_settings")
	_assert(not bool(settings_ui.call("is_difficulty_locked")), "Difficulty unlocked inside Main Zone")
	p0_prof.set("current_zone", Terms.ZoneId.SUNLIT_MEADOW)
	settings_ui.call("refresh_from_settings")
	_assert(bool(settings_ui.call("is_difficulty_locked")), "Difficulty locked outside Main Zone")
	p0_prof.set("current_zone", Terms.ZoneId.MAIN_ZONE)

	# Live Damage Number preview updates
	settings_mgr.set("damage_numbers_mode", Terms.DamageNumberMode.ALL)
	settings_mgr.set("damage_number_size", 2)
	settings_mgr.set("damage_number_animated", false)
	settings_ui.call("refresh_from_settings")
	var prev_all: Dictionary = settings_ui.call("get_damage_preview_state") as Dictionary
	_assert(bool(prev_all.get("normal_visible")) and bool(prev_all.get("crit_visible")), "Live preview shows normal and crit in ALL mode")
	_assert(int(prev_all.get("normal_font_size")) == 24, "Live preview reflects Large font size")

	settings_mgr.call("set_damage_numbers_mode", Terms.DamageNumberMode.CRITS_ONLY)
	settings_ui.call("refresh_from_settings")
	var prev_crit: Dictionary = settings_ui.call("get_damage_preview_state") as Dictionary
	_assert(not bool(prev_crit.get("normal_visible")) and bool(prev_crit.get("crit_visible")), "Live preview hides normal hit in CRITS_ONLY mode")

	settings_mgr.call("set_damage_numbers_mode", Terms.DamageNumberMode.OFF)
	settings_ui.call("refresh_from_settings")
	var prev_off: Dictionary = settings_ui.call("get_damage_preview_state") as Dictionary
	_assert(bool(prev_off.get("off_notice_visible")) and not bool(prev_off.get("crit_visible")), "Live preview displays OFF notice")

	# Confirmation dialog required for reset & character saves preserved
	p0_prof.set("gold", 333)
	p0_prof.set("xp", 120)
	settings_mgr.set("master_volume", 0.25)
	settings_ui.call("request_reset_category", "Audio")
	_assert(bool(settings_ui.call("is_reset_dialog_open")), "Reset requires confirmation dialog")
	_assert_near(float(settings_mgr.get("master_volume")), 0.25, 0.01, "Settings unchanged before confirmation")
	settings_ui.call("cancel_reset")
	_assert(not bool(settings_ui.call("is_reset_dialog_open")), "Cancel closes dialog")
	_assert_near(float(settings_mgr.get("master_volume")), 0.25, 0.01, "Cancel preserves modified setting")

	settings_ui.call("request_reset_category", "Audio")
	settings_ui.call("confirm_reset")
	_assert_near(float(settings_mgr.get("master_volume")), 0.85, 0.01, "Confirming Audio reset restores default master_volume")
	_assert(int(p0_prof.get("gold")) == 333 and int(p0_prof.get("xp")) == 120, "Settings reset NEVER affects CoopSession character saves/progression")

	# =========================================================
	# 3. GameHUD: 4P cards, Minimal/Full, Accessibility, Training & PvP, Signals
	# =========================================================
	var hud: CanvasLayer = hud_script.new() as CanvasLayer
	root.add_child(hud)
	hud.call("set_camera_rig", rig)
	hud.call("set_settings_ui", settings_ui)
	hud.call("refresh_hud")

	_assert(int(hud.call("get_visible_player_card_count")) == 4, "GameHUD displays all 4 local player cards")

	settings_mgr.set("high_contrast_mode", true)
	settings_mgr.set("ui_opacity", 0.65)
	settings_mgr.set("show_quest_markers", false)
	settings_mgr.call("set_hud_layout", Terms.HudLayoutMode.MINIMAL)
	_assert(not bool(hud.call("are_quest_markers_visible")), "GameHUD hides quest markers when disabled")

	settings_mgr.set("show_quest_markers", true)
	settings_mgr.call("set_hud_layout", Terms.HudLayoutMode.FULL)
	_assert(bool(hud.call("are_quest_markers_visible")), "GameHUD shows quest markers when enabled")

	event_bus.emit_signal("pvp_zone_changed", 0, true)
	_assert(bool(hud.call("is_pvp_banner_visible")), "GameHUD shows PvP Arena banner")
	event_bus.emit_signal("training_stats_updated", 2, 145.5, 1820.0, 7)
	_assert(bool(hud.call("is_training_card_visible")), "GameHUD shows Training Grounds DPS card")
	_assert("145.5" in str(hud.call("get_training_card_text")), "Training Grounds card shows live DPS")

	var sig_counts: Dictionary = {"char": 0, "ab": 0, "inv": 0, "map": 0, "svc": 0, "set": 0}
	hud.connect("open_character_requested", func() -> void: sig_counts["char"] += 1)
	hud.connect("open_abilities_requested", func() -> void: sig_counts["ab"] += 1)
	hud.connect("open_inventory_requested", func() -> void: sig_counts["inv"] += 1)
	hud.connect("open_map_requested", func() -> void: sig_counts["map"] += 1)
	hud.connect("open_services_requested", func() -> void: sig_counts["svc"] += 1)
	hud.connect("open_settings_requested", func() -> void: sig_counts["set"] += 1)

	hud.emit_signal("open_character_requested")
	hud.emit_signal("open_abilities_requested")
	hud.emit_signal("open_inventory_requested")
	hud.emit_signal("open_map_requested")
	hud.emit_signal("open_services_requested")
	hud.call("_on_open_settings_pressed")
	_assert(sig_counts["char"] == 1 and sig_counts["ab"] == 1 and sig_counts["inv"] == 1 and sig_counts["map"] == 1 and sig_counts["svc"] == 1 and sig_counts["set"] == 1, "GameHUD quick menu signals fire cleanly")

	hud._process(0.016)
	settings_ui._process(0.016)

	# Cleanup
	hud.free()
	settings_ui.free()
	rig.free()
	world_root.free()
	coop_session.call("reset_default_couch_session")
	world_state.call("reset_state")
	settings_mgr.call("reset_to_defaults")

	if _failures.is_empty():
		print("TEST_SETTINGS_4P_CAMERA_PASS")
		quit(0)
	else:
		printerr("TEST_SETTINGS_4P_CAMERA_FAIL (%d failures)" % _failures.size())
		quit(1)
