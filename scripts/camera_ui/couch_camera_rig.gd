class_name CouchCameraRig
extends Control
## Dynamic Local Couch Play camera rig managing 1-4 shared or split-screen
## SubViewports that share the same main World3D with a fixed isometric angle.

const CAMERA_PITCH_DEG: float = -42.0
const CAMERA_YAW_DEG: float = 45.0
const CAMERA_FOV: float = 44.0

const SPLIT_DISTANCE: float = 14.5
const MERGE_DISTANCE: float = 11.5
const MIN_DIST: float = 17.5
const MAX_DIST: float = 25.0
const SPLIT_CAM_DIST: float = 17.5
const SOLO_CAM_DIST: float = 19.5
const SOLO_MIN_DIST: float = 11.0
const SOLO_MAX_DIST: float = 26.0
const TARGET_HEIGHT_OFFSET: float = 0.78

const POS_DAMP_SPEED: float = 9.0
const ZOOM_DAMP_SPEED: float = 5.5
const SPLIT_DAMP_SPEED: float = 7.5

const PLAYER_ACCENTS: Array[Color] = [
	Color(0.95, 0.52, 0.24),
	Color(0.38, 0.78, 0.72),
	Color(0.76, 0.58, 0.34),
	Color(0.56, 0.78, 0.96),
]

var is_split: bool = false
var split_blend: float = 0.0
var current_distance: float = SOLO_CAM_DIST
var current_distance_b: float = SPLIT_CAM_DIST
var current_distance_c: float = SPLIT_CAM_DIST
var current_distance_d: float = SPLIT_CAM_DIST
var focus_a: Vector3 = Vector3(0.0, TARGET_HEIGHT_OFFSET, 0.0)
var focus_b: Vector3 = Vector3(0.0, TARGET_HEIGHT_OFFSET, 0.0)
var focus_c: Vector3 = Vector3(0.0, TARGET_HEIGHT_OFFSET, 0.0)
var focus_d: Vector3 = Vector3(0.0, TARGET_HEIGHT_OFFSET, 0.0)
var player_distance: float = 0.0
var max_player_distance: float = 0.0
var solo_zoom_distance: float = SOLO_CAM_DIST

var container_a: SubViewportContainer
var viewport_a: SubViewport
var camera_a: Camera3D

var container_b: SubViewportContainer
var viewport_b: SubViewport
var camera_b: Camera3D

var container_c: SubViewportContainer
var viewport_c: SubViewport
var camera_c: Camera3D

var container_d: SubViewportContainer
var viewport_d: SubViewport
var camera_d: Camera3D

var _divider_line: ColorRect
var _divider_accent: ColorRect
var _divider_horiz: ColorRect
var _divider_horiz_accent: ColorRect

var _split_badge_a: PanelContainer
var _split_label_a: Label
var _split_badge_b: PanelContainer
var _split_label_b: Label
var _split_badge_c: PanelContainer
var _split_label_c: Label
var _split_badge_d: PanelContainer
var _split_label_d: Label

var _p3_party_panel: PanelContainer
var _p3_radar_area: Control
var _p3_radar_dots: Array[ColorRect] = []
var _p3_status_labels: Array[Label] = []

var _tracked_targets: Array[Node3D] = []
var _target_world_3d: World3D = null
var _fixed_basis: Basis = Basis.IDENTITY
var _offset_dir: Vector3 = Vector3(0.0, 0.7, 0.7)
var _initialized_ui: bool = false
var _has_snapped: bool = false
var _solo_zoom_overridden: bool = false
var _active_player_count: int = 1

var _shake_intensity: float = 0.0
var _shake_duration: float = 0.0
var _shake_timer: float = 0.0
var _shake_phase: float = 0.0


func _init() -> void:
	_fixed_basis = Basis.from_euler(Vector3(
		deg_to_rad(CAMERA_PITCH_DEG),
		deg_to_rad(CAMERA_YAW_DEG),
		0.0
	))
	_offset_dir = (_fixed_basis * Vector3(0.0, 0.0, 1.0)).normalized()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_ensure_setup()
	if _target_world_3d == null:
		var parent_vp: Viewport = get_viewport()
		if parent_vp != null and parent_vp.world_3d != null:
			set_world_3d(parent_vp.world_3d)
	if not EventBus.camera_shake_requested.is_connected(_on_camera_shake_requested):
		EventBus.camera_shake_requested.connect(_on_camera_shake_requested)
	update_camera(0.0)


func _exit_tree() -> void:
	if EventBus.camera_shake_requested.is_connected(_on_camera_shake_requested):
		EventBus.camera_shake_requested.disconnect(_on_camera_shake_requested)


func _process(delta: float) -> void:
	update_camera(delta)


func _create_viewport_pipeline(suffix: String, default_size: Vector2i, enable_audio: bool) -> Dictionary:
	var cont: SubViewportContainer = SubViewportContainer.new()
	cont.name = "ViewportContainer" + suffix
	cont.stretch = true
	cont.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cont.anchor_left = 0.0
	cont.anchor_top = 0.0
	cont.anchor_right = 1.0
	cont.anchor_bottom = 1.0
	cont.visible = (suffix == "A")
	add_child(cont)

	var vp: SubViewport = SubViewport.new()
	vp.name = "Viewport" + suffix
	vp.size = default_size
	vp.own_world_3d = false
	vp.handle_input_locally = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if suffix == "A" else SubViewport.UPDATE_DISABLED
	vp.msaa_3d = Viewport.MSAA_2X
	vp.use_debanding = true
	vp.positional_shadow_atlas_size = 2048
	vp.positional_shadow_atlas_16_bits = true
	if enable_audio:
		vp.audio_listener_enable_3d = true
	cont.add_child(vp)

	var cam: Camera3D = Camera3D.new()
	cam.name = "Camera" + suffix
	cam.fov = CAMERA_FOV
	cam.near = 0.2
	cam.far = 260.0
	cam.current = true
	vp.add_child(cam)

	return {
		"container": cont,
		"viewport": vp,
		"camera": cam,
	}


func _ensure_setup() -> void:
	if _initialized_ui:
		return
	_initialized_ui = true

	var pipe_a: Dictionary = _create_viewport_pipeline("A", Vector2i(1280, 720), true)
	container_a = pipe_a["container"] as SubViewportContainer
	viewport_a = pipe_a["viewport"] as SubViewport
	camera_a = pipe_a["camera"] as Camera3D

	var pipe_b: Dictionary = _create_viewport_pipeline("B", Vector2i(640, 720), false)
	container_b = pipe_b["container"] as SubViewportContainer
	viewport_b = pipe_b["viewport"] as SubViewport
	camera_b = pipe_b["camera"] as Camera3D

	var pipe_c: Dictionary = _create_viewport_pipeline("C", Vector2i(640, 360), false)
	container_c = pipe_c["container"] as SubViewportContainer
	viewport_c = pipe_c["viewport"] as SubViewport
	camera_c = pipe_c["camera"] as Camera3D

	var pipe_d: Dictionary = _create_viewport_pipeline("D", Vector2i(640, 360), false)
	container_d = pipe_d["container"] as SubViewportContainer
	viewport_d = pipe_d["viewport"] as SubViewport
	camera_d = pipe_d["camera"] as Camera3D

	_build_split_chrome()

	if _target_world_3d != null:
		set_world_3d(_target_world_3d)


func _build_split_chrome() -> void:
	_divider_line = ColorRect.new()
	_divider_line.name = "SplitDivider"
	_divider_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_divider_line.color = Color(0.16, 0.12, 0.09, 0.92)
	_divider_line.anchor_left = 0.5
	_divider_line.anchor_right = 0.5
	_divider_line.anchor_top = 0.0
	_divider_line.anchor_bottom = 1.0
	_divider_line.offset_left = -2.5
	_divider_line.offset_right = 2.5
	_divider_line.visible = false
	add_child(_divider_line)

	_divider_accent = ColorRect.new()
	_divider_accent.name = "SplitDividerAccent"
	_divider_accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_divider_accent.color = Color(0.93, 0.85, 0.68, 0.75)
	_divider_accent.anchor_left = 0.5
	_divider_accent.anchor_right = 0.5
	_divider_accent.anchor_top = 0.0
	_divider_accent.anchor_bottom = 1.0
	_divider_accent.offset_left = -0.5
	_divider_accent.offset_right = 0.5
	_divider_line.add_child(_divider_accent)

	_divider_horiz = ColorRect.new()
	_divider_horiz.name = "SplitDividerHorizontal"
	_divider_horiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_divider_horiz.color = Color(0.16, 0.12, 0.09, 0.92)
	_divider_horiz.anchor_left = 0.0
	_divider_horiz.anchor_right = 1.0
	_divider_horiz.anchor_top = 0.5
	_divider_horiz.anchor_bottom = 0.5
	_divider_horiz.offset_top = -2.5
	_divider_horiz.offset_bottom = 2.5
	_divider_horiz.visible = false
	add_child(_divider_horiz)

	_divider_horiz_accent = ColorRect.new()
	_divider_horiz_accent.name = "SplitDividerHorizAccent"
	_divider_horiz_accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_divider_horiz_accent.color = Color(0.93, 0.85, 0.68, 0.75)
	_divider_horiz_accent.anchor_left = 0.0
	_divider_horiz_accent.anchor_right = 1.0
	_divider_horiz_accent.anchor_top = 0.5
	_divider_horiz_accent.anchor_bottom = 0.5
	_divider_horiz_accent.offset_top = -0.5
	_divider_horiz_accent.offset_bottom = 0.5
	_divider_horiz.add_child(_divider_horiz_accent)

	_build_p3_party_panel()

	_split_badge_a = _create_split_nameplate("SplitNameplateA", "P1 · Pip", PLAYER_ACCENTS[0])
	_split_label_a = _split_badge_a.get_node("Label") as Label
	add_child(_split_badge_a)

	_split_badge_b = _create_split_nameplate("SplitNameplateB", "P2 · Clover", PLAYER_ACCENTS[1])
	_split_label_b = _split_badge_b.get_node("Label") as Label
	add_child(_split_badge_b)

	_split_badge_c = _create_split_nameplate("SplitNameplateC", "P3 · Bramble", PLAYER_ACCENTS[2])
	_split_label_c = _split_badge_c.get_node("Label") as Label
	add_child(_split_badge_c)

	_split_badge_d = _create_split_nameplate("SplitNameplateD", "P4 · Willow", PLAYER_ACCENTS[3])
	_split_label_d = _split_badge_d.get_node("Label") as Label
	add_child(_split_badge_d)


func _build_p3_party_panel() -> void:
	_p3_party_panel = PanelContainer.new()
	_p3_party_panel.name = "ThreePlayerPartyPanel"
	_p3_party_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_p3_party_panel.visible = false

	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.12, 0.09, 0.07, 0.94)
	style.border_color = Color(0.84, 0.68, 0.34, 0.65)
	style.set_border_width_all(1)
	style.content_margin_left = 18.0
	style.content_margin_right = 18.0
	style.content_margin_top = 14.0
	style.content_margin_bottom = 14.0
	_p3_party_panel.add_theme_stylebox_override("panel", style)
	add_child(_p3_party_panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 8)
	_p3_party_panel.add_child(vbox)

	var header: Label = Label.new()
	header.text = "Party Radar · 3-Player Split"
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_theme_font_size_override("font_size", 14)
	header.add_theme_color_override("font_color", Color(0.95, 0.78, 0.32))
	vbox.add_child(header)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hbox.add_theme_constant_override("separation", 14)
	vbox.add_child(hbox)

	var radar_box: PanelContainer = PanelContainer.new()
	radar_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	radar_box.custom_minimum_size = Vector2(160.0, 140.0)
	var radar_style: StyleBoxFlat = StyleBoxFlat.new()
	radar_style.bg_color = Color(0.08, 0.06, 0.05, 0.92)
	radar_style.border_color = Color(0.55, 0.44, 0.24, 0.7)
	radar_style.set_border_width_all(1)
	radar_style.set_corner_radius_all(8)
	radar_box.add_theme_stylebox_override("panel", radar_style)
	hbox.add_child(radar_box)

	_p3_radar_area = Control.new()
	_p3_radar_area.name = "RadarCanvas"
	_p3_radar_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_p3_radar_area.custom_minimum_size = Vector2(150.0, 130.0)
	radar_box.add_child(_p3_radar_area)

	_p3_radar_dots.clear()
	for i: int in range(3):
		var dot: ColorRect = ColorRect.new()
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.custom_minimum_size = Vector2(10.0, 10.0)
		dot.size = Vector2(10.0, 10.0)
		dot.color = PLAYER_ACCENTS[i]
		_p3_radar_area.add_child(dot)
		_p3_radar_dots.append(dot)

	var info_col: VBoxContainer = VBoxContainer.new()
	info_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_col.alignment = BoxContainer.ALIGNMENT_CENTER
	info_col.add_theme_constant_override("separation", 6)
	hbox.add_child(info_col)

	_p3_status_labels.clear()
	for i: int in range(3):
		var lbl: Label = Label.new()
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.add_theme_color_override("font_color", Color(0.96, 0.91, 0.80))
		info_col.add_child(lbl)
		_p3_status_labels.append(lbl)

	var merge_hint: Label = Label.new()
	merge_hint.text = "Regroup within %.1fm to merge view" % MERGE_DISTANCE
	merge_hint.add_theme_font_size_override("font_size", 11)
	merge_hint.add_theme_color_override("font_color", Color(0.80, 0.74, 0.64))
	info_col.add_child(merge_hint)


func _create_split_nameplate(node_name: String, default_text: String, accent: Color) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = node_name
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.visible = false

	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.16, 0.12, 0.09, 0.78)
	style.border_color = Color(accent.r, accent.g, accent.b, 0.85)
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 10.0
	style.content_margin_right = 10.0
	style.content_margin_top = 3.0
	style.content_margin_bottom = 3.0
	panel.add_theme_stylebox_override("panel", style)

	var label: Label = Label.new()
	label.name = "Label"
	label.text = default_text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", Color(0.96, 0.91, 0.80))
	panel.add_child(label)

	return panel


func set_world_3d(w: World3D) -> void:
	_ensure_setup()
	_target_world_3d = w
	if viewport_a != null:
		viewport_a.world_3d = w
	if viewport_b != null:
		viewport_b.world_3d = w
	if viewport_c != null:
		viewport_c.world_3d = w
	if viewport_d != null:
		viewport_d.world_3d = w


func get_world_3d_shared() -> World3D:
	return _target_world_3d


func set_tracked_targets(targets: Array[Node3D]) -> void:
	_ensure_setup()
	_tracked_targets = targets.duplicate()
	_has_snapped = false
	_refresh_split_nameplates()


func get_tracked_targets() -> Array[Node3D]:
	return _tracked_targets.duplicate()


func get_fixed_offset_direction() -> Vector3:
	return _offset_dir


func set_solo_zoom(dist: float) -> void:
	_solo_zoom_overridden = true
	solo_zoom_distance = clampf(dist, SOLO_MIN_DIST, SOLO_MAX_DIST)


func adjust_solo_zoom(delta_dist: float) -> void:
	# Individual zoom adjustment is only available in single-player / non-couch framing
	if _get_valid_targets().size() > 1:
		return
	var next_dist: float = clampf(get_solo_zoom() + delta_dist, SOLO_MIN_DIST, SOLO_MAX_DIST)
	set_solo_zoom(next_dist)


func clear_solo_zoom_override() -> void:
	_solo_zoom_overridden = false


func get_solo_zoom() -> float:
	if _solo_zoom_overridden:
		return solo_zoom_distance
	return clampf(SOLO_CAM_DIST / maxf(0.5, SettingsManager.camera_zoom), SOLO_MIN_DIST, SOLO_MAX_DIST)


func get_active_viewport_count() -> int:
	var count: int = 0
	for vp: SubViewport in [viewport_a, viewport_b, viewport_c, viewport_d]:
		if vp != null and vp.render_target_update_mode != SubViewport.UPDATE_DISABLED:
			count += 1
	return count


func snap_to_targets() -> void:
	_has_snapped = false
	update_camera(0.0)


func _refresh_split_nameplates() -> void:
	var locals: Array[CoopSession.PlayerProfile] = CoopSession.get_local_players()
	var labels: Array[Label] = [_split_label_a, _split_label_b, _split_label_c, _split_label_d]
	var badges: Array[PanelContainer] = [_split_badge_a, _split_badge_b, _split_badge_c, _split_badge_d]
	for i: int in range(4):
		if labels[i] == null:
			continue
		if i < locals.size():
			labels[i].text = "P%d · %s" % [i + 1, locals[i].display_name]
			var style: StyleBoxFlat = badges[i].get_theme_stylebox("panel") as StyleBoxFlat
			if style != null:
				var acc: Color = locals[i].accent_color
				style.border_color = Color(acc.r, acc.g, acc.b, 0.88)
		else:
			labels[i].text = "P%d" % (i + 1)


func _get_valid_targets() -> Array[Node3D]:
	var valid: Array[Node3D] = []
	for node: Node3D in _tracked_targets:
		if node != null and is_instance_valid(node):
			valid.append(node)
			if valid.size() >= 4:
				break
	return valid


func update_camera(delta: float) -> void:
	_ensure_setup()

	var valid: Array[Node3D] = _get_valid_targets()
	_active_player_count = maxi(1, valid.size())

	var target_focus_a: Vector3 = focus_a
	var target_focus_b: Vector3 = focus_b
	var target_focus_c: Vector3 = focus_c
	var target_focus_d: Vector3 = focus_d
	var target_dist_a: float = current_distance
	var target_dist_b: float = SPLIT_CAM_DIST
	var target_dist_c: float = SPLIT_CAM_DIST
	var target_dist_d: float = SPLIT_CAM_DIST

	if valid.size() >= 2:
		var max_pair_dist: float = 0.0
		for i: int in range(valid.size()):
			for j: int in range(i + 1, valid.size()):
				var d: float = valid[i].global_position.distance_to(valid[j].global_position)
				if d > max_pair_dist:
					max_pair_dist = d
		player_distance = max_pair_dist
		max_player_distance = max_pair_dist

		# Hysteresis threshold: prevents split/merge flicker at the boundary
		if not is_split:
			if max_pair_dist > SPLIT_DISTANCE:
				is_split = true
		else:
			if max_pair_dist < MERGE_DISTANCE:
				is_split = false

		var h_off: Vector3 = Vector3(0.0, TARGET_HEIGHT_OFFSET, 0.0)
		target_focus_b = valid[1].global_position + h_off
		target_focus_c = (valid[2].global_position + h_off) if valid.size() >= 3 else target_focus_b
		target_focus_d = (valid[3].global_position + h_off) if valid.size() >= 4 else target_focus_c

		if is_split:
			target_focus_a = valid[0].global_position + h_off
			target_dist_a = SPLIT_CAM_DIST
			target_dist_b = SPLIT_CAM_DIST
			target_dist_c = SPLIT_CAM_DIST
			target_dist_d = SPLIT_CAM_DIST
		else:
			var sum_pos: Vector3 = Vector3.ZERO
			for t: Node3D in valid:
				sum_pos += t.global_position
			var midpoint: Vector3 = sum_pos / float(valid.size())
			target_focus_a = midpoint + h_off
			var zoom_t: float = clampf((max_pair_dist - 2.0) / maxf(0.1, SPLIT_DISTANCE - 2.0), 0.0, 1.0)
			target_dist_a = lerpf(MIN_DIST, MAX_DIST, zoom_t)
	elif valid.size() == 1:
		player_distance = 0.0
		max_player_distance = 0.0
		is_split = false
		target_focus_a = valid[0].global_position + Vector3(0.0, TARGET_HEIGHT_OFFSET, 0.0)
		target_focus_b = target_focus_a
		target_focus_c = target_focus_a
		target_focus_d = target_focus_a
		target_dist_a = get_solo_zoom()
	else:
		player_distance = 0.0
		max_player_distance = 0.0
		is_split = false

	if not _has_snapped and not valid.is_empty():
		focus_a = target_focus_a
		focus_b = target_focus_b
		focus_c = target_focus_c
		focus_d = target_focus_d
		current_distance = target_dist_a
		current_distance_b = target_dist_b
		current_distance_c = target_dist_c
		current_distance_d = target_dist_d
		split_blend = 1.0 if is_split else 0.0
		_has_snapped = true
	elif delta > 0.0:
		var smooth_mult: float = 0.65 + clampf(SettingsManager.camera_smoothness, 0.1, 1.0) * 0.45
		var pos_alpha: float = 1.0 - exp(-POS_DAMP_SPEED * smooth_mult * delta)
		var zoom_alpha: float = 1.0 - exp(-ZOOM_DAMP_SPEED * delta)
		var split_alpha: float = 1.0 - exp(-SPLIT_DAMP_SPEED * delta)
		focus_a = focus_a.lerp(target_focus_a, pos_alpha)
		focus_b = focus_b.lerp(target_focus_b, pos_alpha)
		focus_c = focus_c.lerp(target_focus_c, pos_alpha)
		focus_d = focus_d.lerp(target_focus_d, pos_alpha)
		current_distance = lerpf(current_distance, target_dist_a, zoom_alpha)
		current_distance_b = lerpf(current_distance_b, target_dist_b, zoom_alpha)
		current_distance_c = lerpf(current_distance_c, target_dist_c, zoom_alpha)
		current_distance_d = lerpf(current_distance_d, target_dist_d, zoom_alpha)
		var target_blend: float = 1.0 if is_split else 0.0
		split_blend = lerpf(split_blend, target_blend, split_alpha)
		if absf(split_blend - target_blend) < 0.002:
			split_blend = target_blend
	else:
		var target_blend: float = 1.0 if is_split else 0.0
		if _has_snapped:
			split_blend = target_blend

	_apply_split_layout(valid.size())
	_update_p3_party_panel(valid)
	var shake_offset: Vector3 = _update_shake(delta)
	_apply_camera_transforms(shake_offset)


func _position_nameplate(badge: PanelContainer, anchor_x: float, anchor_y: float, bottom_margin: float) -> void:
	if badge == null:
		return
	badge.anchor_left = anchor_x
	badge.anchor_right = anchor_x
	badge.anchor_top = anchor_y
	badge.anchor_bottom = anchor_y
	badge.offset_left = -68.0
	badge.offset_right = 68.0
	badge.offset_top = -(bottom_margin + 28.0)
	badge.offset_bottom = -bottom_margin


func _apply_split_layout(target_count: int) -> void:
	var split_active_or_blending: bool = (target_count >= 2) and (is_split or split_blend > 0.005)
	var badge_visible: bool = split_active_or_blending and split_blend > 0.05

	if not split_active_or_blending:
		container_a.anchor_left = 0.0
		container_a.anchor_top = 0.0
		container_a.anchor_right = 1.0
		container_a.anchor_bottom = 1.0
		container_a.visible = true
		viewport_a.render_target_update_mode = SubViewport.UPDATE_ALWAYS

		container_b.visible = false
		viewport_b.render_target_update_mode = SubViewport.UPDATE_DISABLED
		container_c.visible = false
		viewport_c.render_target_update_mode = SubViewport.UPDATE_DISABLED
		container_d.visible = false
		viewport_d.render_target_update_mode = SubViewport.UPDATE_DISABLED

		if _divider_line != null:
			_divider_line.visible = false
		if _divider_horiz != null:
			_divider_horiz.visible = false
		if _p3_party_panel != null:
			_p3_party_panel.visible = false
		for badge: PanelContainer in [_split_badge_a, _split_badge_b, _split_badge_c, _split_badge_d]:
			if badge != null:
				badge.visible = false
		return

	if target_count == 2:
		var divider_x: float = lerpf(1.0, 0.5, split_blend)

		container_a.anchor_left = 0.0
		container_a.anchor_top = 0.0
		container_a.anchor_right = divider_x
		container_a.anchor_bottom = 1.0
		container_a.visible = true
		viewport_a.render_target_update_mode = SubViewport.UPDATE_ALWAYS

		container_b.anchor_left = divider_x
		container_b.anchor_top = 0.0
		container_b.anchor_right = 1.0
		container_b.anchor_bottom = 1.0
		container_b.visible = true
		viewport_b.render_target_update_mode = SubViewport.UPDATE_ALWAYS

		container_c.visible = false
		viewport_c.render_target_update_mode = SubViewport.UPDATE_DISABLED
		container_d.visible = false
		viewport_d.render_target_update_mode = SubViewport.UPDATE_DISABLED

		if _divider_line != null:
			_divider_line.visible = split_blend > 0.01
			_divider_line.anchor_left = divider_x
			_divider_line.anchor_right = divider_x
			_divider_line.modulate.a = split_blend
		if _divider_horiz != null:
			_divider_horiz.visible = false
		if _p3_party_panel != null:
			_p3_party_panel.visible = false

		_position_nameplate(_split_badge_a, 0.25, 1.0, 48.0)
		_position_nameplate(_split_badge_b, 0.75, 1.0, 48.0)
		_split_badge_a.visible = badge_visible
		_split_badge_b.visible = badge_visible
		_split_badge_a.modulate.a = split_blend
		_split_badge_b.modulate.a = split_blend
		_split_badge_c.visible = false
		_split_badge_d.visible = false
		return

	# 3 or 4 players: 2x2 quadrant grid
	var split_x: float = lerpf(1.0, 0.5, split_blend)
	var split_y: float = lerpf(1.0, 0.5, split_blend)

	container_a.anchor_left = 0.0
	container_a.anchor_top = 0.0
	container_a.anchor_right = split_x
	container_a.anchor_bottom = split_y
	container_a.visible = true
	viewport_a.render_target_update_mode = SubViewport.UPDATE_ALWAYS

	container_b.anchor_left = split_x
	container_b.anchor_top = 0.0
	container_b.anchor_right = 1.0
	container_b.anchor_bottom = split_y
	container_b.visible = true
	viewport_b.render_target_update_mode = SubViewport.UPDATE_ALWAYS

	container_c.anchor_left = 0.0
	container_c.anchor_top = split_y
	container_c.anchor_right = split_x
	container_c.anchor_bottom = 1.0
	container_c.visible = true
	viewport_c.render_target_update_mode = SubViewport.UPDATE_ALWAYS

	if target_count >= 4:
		container_d.anchor_left = split_x
		container_d.anchor_top = split_y
		container_d.anchor_right = 1.0
		container_d.anchor_bottom = 1.0
		container_d.visible = true
		viewport_d.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		if _p3_party_panel != null:
			_p3_party_panel.visible = false
	else:
		container_d.visible = false
		viewport_d.render_target_update_mode = SubViewport.UPDATE_DISABLED
		if _p3_party_panel != null:
			_p3_party_panel.anchor_left = split_x
			_p3_party_panel.anchor_top = split_y
			_p3_party_panel.anchor_right = 1.0
			_p3_party_panel.anchor_bottom = 1.0
			_p3_party_panel.visible = split_blend > 0.01
			_p3_party_panel.modulate.a = split_blend

	if _divider_line != null:
		_divider_line.visible = split_blend > 0.01
		_divider_line.anchor_left = split_x
		_divider_line.anchor_right = split_x
		_divider_line.modulate.a = split_blend
	if _divider_horiz != null:
		_divider_horiz.visible = split_blend > 0.01
		_divider_horiz.anchor_top = split_y
		_divider_horiz.anchor_bottom = split_y
		_divider_horiz.modulate.a = split_blend

	_position_nameplate(_split_badge_a, 0.25, 0.5, 10.0)
	_position_nameplate(_split_badge_b, 0.75, 0.5, 10.0)
	_position_nameplate(_split_badge_c, 0.25, 1.0, 44.0)
	_position_nameplate(_split_badge_d, 0.75, 1.0, 44.0)

	_split_badge_a.visible = badge_visible
	_split_badge_b.visible = badge_visible
	_split_badge_c.visible = badge_visible
	_split_badge_d.visible = badge_visible and target_count >= 4
	_split_badge_a.modulate.a = split_blend
	_split_badge_b.modulate.a = split_blend
	_split_badge_c.modulate.a = split_blend
	_split_badge_d.modulate.a = split_blend


func _update_p3_party_panel(valid: Array[Node3D]) -> void:
	if _p3_party_panel == null or not _p3_party_panel.visible or valid.size() != 3:
		return

	var center: Vector3 = (valid[0].global_position + valid[1].global_position + valid[2].global_position) / 3.0
	var max_r: float = 12.0
	for t: Node3D in valid:
		max_r = maxf(max_r, t.global_position.distance_to(center))
	var area_size: Vector2 = _p3_radar_area.size
	if area_size.x < 10.0:
		area_size = Vector2(150.0, 130.0)

	var locals: Array[CoopSession.PlayerProfile] = CoopSession.get_local_players()
	for i: int in range(3):
		var pos: Vector3 = valid[i].global_position
		var rel: Vector3 = pos - center
		var nx: float = clampf(rel.x / max_r, -1.0, 1.0)
		var nz: float = clampf(rel.z / max_r, -1.0, 1.0)
		var dot: ColorRect = _p3_radar_dots[i]
		dot.position = Vector2(
			area_size.x * 0.5 + nx * (area_size.x * 0.38) - 5.0,
			area_size.y * 0.5 + nz * (area_size.y * 0.38) - 5.0
		)
		var p_name: String = locals[i].display_name if i < locals.size() else ("Player %d" % (i + 1))
		var dist_to_center: float = pos.distance_to(center)
		_p3_status_labels[i].text = "P%d %s · %.1fm from group" % [i + 1, p_name, dist_to_center]


func _apply_camera_transforms(shake_offset: Vector3) -> void:
	var cam_a_pos: Vector3 = focus_a + _offset_dir * current_distance + shake_offset
	camera_a.global_transform = Transform3D(_fixed_basis, cam_a_pos)

	var cam_b_pos: Vector3 = focus_b + _offset_dir * current_distance_b + shake_offset
	camera_b.global_transform = Transform3D(_fixed_basis, cam_b_pos)

	var cam_c_pos: Vector3 = focus_c + _offset_dir * current_distance_c + shake_offset
	camera_c.global_transform = Transform3D(_fixed_basis, cam_c_pos)

	var cam_d_pos: Vector3 = focus_d + _offset_dir * current_distance_d + shake_offset
	camera_d.global_transform = Transform3D(_fixed_basis, cam_d_pos)


func _on_camera_shake_requested(intensity: float, duration: float) -> void:
	var scale_factor: float = SettingsManager.screen_shake
	if SettingsManager.reduced_motion:
		scale_factor *= 0.25
	if scale_factor <= 0.001:
		return
	var scaled_intensity: float = clampf(intensity * scale_factor, 0.0, 0.9)
	if scaled_intensity >= _shake_intensity or _shake_timer <= 0.0:
		_shake_intensity = scaled_intensity
		_shake_duration = maxf(0.05, duration)
		_shake_timer = _shake_duration


func _update_shake(delta: float) -> Vector3:
	if _shake_timer <= 0.0 or delta <= 0.0:
		_shake_intensity = 0.0
		return Vector3.ZERO
	_shake_timer = maxf(0.0, _shake_timer - delta)
	_shake_phase += delta * 52.0
	var decay: float = _shake_timer / maxf(0.001, _shake_duration)
	var amp: float = _shake_intensity * decay
	var x_off: float = sin(_shake_phase) * amp
	var y_off: float = cos(_shake_phase * 1.37) * amp * 0.7
	return _fixed_basis.x * x_off + _fixed_basis.y * y_off


func _pick_slot_for_projection(world_pos: Vector3, preferred_player_index: int) -> int:
	if not (is_split or split_blend >= 0.5) or _active_player_count <= 1:
		return 0
	var active_slots: int = clampi(_active_player_count, 2, 4)
	if preferred_player_index >= 0 and preferred_player_index < active_slots:
		return preferred_player_index

	var focuses: Array[Vector3] = [focus_a, focus_b, focus_c, focus_d]
	var best_idx: int = 0
	var best_dist_sq: float = world_pos.distance_squared_to(focuses[0])
	for i: int in range(1, active_slots):
		var d_sq: float = world_pos.distance_squared_to(focuses[i])
		if d_sq < best_dist_sq:
			best_dist_sq = d_sq
			best_idx = i
	return best_idx


func project_world_to_screen(world_pos: Vector3, preferred_player_index: int = 0) -> Dictionary:
	_ensure_setup()

	var slot: int = _pick_slot_for_projection(world_pos, preferred_player_index)
	var cams: Array[Camera3D] = [camera_a, camera_b, camera_c, camera_d]
	var vps: Array[SubViewport] = [viewport_a, viewport_b, viewport_c, viewport_d]
	var conts: Array[SubViewportContainer] = [container_a, container_b, container_c, container_d]

	var cam: Camera3D = cams[slot]
	var vp: SubViewport = vps[slot]
	var container: SubViewportContainer = conts[slot]

	if cam == null or vp == null or container == null:
		return {"visible": false, "screen_pos": Vector2.ZERO}

	if cam.is_position_behind(world_pos):
		return {"visible": false, "screen_pos": Vector2.ZERO}

	var vp_pos: Vector2 = cam.unproject_position(world_pos)
	var vp_size: Vector2 = Vector2(vp.size)
	var cont_size: Vector2 = container.size
	var cont_pos: Vector2 = container.position

	# Headless or pre-layout fallback using container anchor bounds
	if cont_size.x <= 1.0 or cont_size.y <= 1.0:
		var fallback_total: Vector2 = size if size.x > 1.0 else Vector2(1280.0, 720.0)
		cont_pos = Vector2(
			fallback_total.x * container.anchor_left,
			fallback_total.y * container.anchor_top
		)
		cont_size = Vector2(
			fallback_total.x * (container.anchor_right - container.anchor_left),
			fallback_total.y * (container.anchor_bottom - container.anchor_top)
		)

	var scale_vec: Vector2 = Vector2.ONE
	if vp_size.x > 1.0 and vp_size.y > 1.0:
		scale_vec = Vector2(cont_size.x / vp_size.x, cont_size.y / vp_size.y)

	var screen_pos: Vector2 = cont_pos + vp_pos * scale_vec
	var rect: Rect2 = Rect2(cont_pos, cont_size)
	var margin: float = 24.0
	var expanded_rect: Rect2 = rect.grow(margin)
	var is_vis: bool = expanded_rect.has_point(screen_pos)

	return {
		"visible": is_vis,
		"screen_pos": screen_pos,
	}
