class_name CouchCameraRig
extends Control
## Dynamic Local Couch Play camera rig managing shared and split-screen
## SubViewports that share the same main World3D with a fixed isometric angle.

const CAMERA_PITCH_DEG: float = -42.0
const CAMERA_YAW_DEG: float = 45.0
const CAMERA_FOV: float = 42.0

const SPLIT_DISTANCE: float = 14.5
const MERGE_DISTANCE: float = 11.5
const MIN_DIST: float = 16.5
const MAX_DIST: float = 25.0
const SPLIT_CAM_DIST: float = 18.0
const SOLO_CAM_DIST: float = 18.0
const TARGET_HEIGHT_OFFSET: float = 0.85

const POS_DAMP_SPEED: float = 8.0
const ZOOM_DAMP_SPEED: float = 5.0
const SPLIT_DAMP_SPEED: float = 7.5

var is_split: bool = false
var split_blend: float = 0.0
var current_distance: float = SOLO_CAM_DIST
var current_distance_b: float = SPLIT_CAM_DIST
var focus_a: Vector3 = Vector3(0.0, TARGET_HEIGHT_OFFSET, 0.0)
var focus_b: Vector3 = Vector3(0.0, TARGET_HEIGHT_OFFSET, 0.0)
var player_distance: float = 0.0

var container_a: SubViewportContainer
var viewport_a: SubViewport
var camera_a: Camera3D

var container_b: SubViewportContainer
var viewport_b: SubViewport
var camera_b: Camera3D

var _divider_line: ColorRect
var _divider_accent: ColorRect
var _split_badge_a: PanelContainer
var _split_label_a: Label
var _split_badge_b: PanelContainer
var _split_label_b: Label

var _tracked_targets: Array[Node3D] = []
var _target_world_3d: World3D = null
var _fixed_basis: Basis = Basis.IDENTITY
var _offset_dir: Vector3 = Vector3(0.0, 0.7, 0.7)
var _initialized_ui: bool = false
var _has_snapped: bool = false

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


func _ensure_setup() -> void:
	if _initialized_ui:
		return
	_initialized_ui = true

	container_a = SubViewportContainer.new()
	container_a.name = "ViewportContainerA"
	container_a.stretch = true
	container_a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container_a.anchor_left = 0.0
	container_a.anchor_top = 0.0
	container_a.anchor_right = 1.0
	container_a.anchor_bottom = 1.0
	add_child(container_a)

	viewport_a = SubViewport.new()
	viewport_a.name = "ViewportA"
	viewport_a.size = Vector2i(1280, 720)
	viewport_a.handle_input_locally = false
	viewport_a.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport_a.msaa_3d = Viewport.MSAA_2X
	viewport_a.audio_listener_enable_3d = true
	container_a.add_child(viewport_a)

	camera_a = Camera3D.new()
	camera_a.name = "CameraA"
	camera_a.fov = CAMERA_FOV
	camera_a.near = 0.2
	camera_a.far = 260.0
	camera_a.current = true
	viewport_a.add_child(camera_a)

	container_b = SubViewportContainer.new()
	container_b.name = "ViewportContainerB"
	container_b.stretch = true
	container_b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container_b.anchor_left = 1.0
	container_b.anchor_top = 0.0
	container_b.anchor_right = 1.0
	container_b.anchor_bottom = 1.0
	container_b.visible = false
	add_child(container_b)

	viewport_b = SubViewport.new()
	viewport_b.name = "ViewportB"
	viewport_b.size = Vector2i(640, 720)
	viewport_b.handle_input_locally = false
	viewport_b.render_target_update_mode = SubViewport.UPDATE_DISABLED
	viewport_b.msaa_3d = Viewport.MSAA_2X
	container_b.add_child(viewport_b)

	camera_b = Camera3D.new()
	camera_b.name = "CameraB"
	camera_b.fov = CAMERA_FOV
	camera_b.near = 0.2
	camera_b.far = 260.0
	camera_b.current = true
	viewport_b.add_child(camera_b)

	_build_split_chrome()

	if _target_world_3d != null:
		viewport_a.world_3d = _target_world_3d
		viewport_b.world_3d = _target_world_3d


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

	_split_badge_a = _create_split_nameplate("SplitNameplateA", "P1 · Pip", Color(0.95, 0.52, 0.24))
	_split_badge_a.anchor_left = 0.25
	_split_badge_a.anchor_right = 0.25
	_split_badge_a.anchor_top = 1.0
	_split_badge_a.anchor_bottom = 1.0
	_split_badge_a.offset_left = -64.0
	_split_badge_a.offset_right = 64.0
	_split_badge_a.offset_top = -76.0
	_split_badge_a.offset_bottom = -48.0
	_split_label_a = _split_badge_a.get_node("Label") as Label
	add_child(_split_badge_a)

	_split_badge_b = _create_split_nameplate("SplitNameplateB", "P2 · Clover", Color(0.38, 0.78, 0.72))
	_split_badge_b.anchor_left = 0.75
	_split_badge_b.anchor_right = 0.75
	_split_badge_b.anchor_top = 1.0
	_split_badge_b.anchor_bottom = 1.0
	_split_badge_b.offset_left = -64.0
	_split_badge_b.offset_right = 64.0
	_split_badge_b.offset_top = -76.0
	_split_badge_b.offset_bottom = -48.0
	_split_label_b = _split_badge_b.get_node("Label") as Label
	add_child(_split_badge_b)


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


func snap_to_targets() -> void:
	_has_snapped = false
	update_camera(0.0)


func _refresh_split_nameplates() -> void:
	var locals: Array[CoopSession.PlayerProfile] = CoopSession.get_local_players()
	if _split_label_a != null and locals.size() >= 1:
		_split_label_a.text = "P1 · " + locals[0].display_name
	if _split_label_b != null and locals.size() >= 2:
		_split_label_b.text = "P2 · " + locals[1].display_name


func _get_valid_targets() -> Array[Node3D]:
	var valid: Array[Node3D] = []
	for node: Node3D in _tracked_targets:
		if node != null and is_instance_valid(node):
			valid.append(node)
	return valid


func update_camera(delta: float) -> void:
	_ensure_setup()

	var valid: Array[Node3D] = _get_valid_targets()
	var target_focus_a: Vector3 = focus_a
	var target_focus_b: Vector3 = focus_b
	var target_dist_a: float = current_distance
	var target_dist_b: float = SPLIT_CAM_DIST

	if valid.size() >= 2:
		var p1_pos: Vector3 = valid[0].global_position
		var p2_pos: Vector3 = valid[1].global_position
		player_distance = p1_pos.distance_to(p2_pos)

		# Hysteresis threshold: prevents split/merge flicker at the boundary
		if not is_split:
			if player_distance > SPLIT_DISTANCE:
				is_split = true
		else:
			if player_distance < MERGE_DISTANCE:
				is_split = false

		if is_split:
			target_focus_a = p1_pos + Vector3(0.0, TARGET_HEIGHT_OFFSET, 0.0)
			target_focus_b = p2_pos + Vector3(0.0, TARGET_HEIGHT_OFFSET, 0.0)
			target_dist_a = SPLIT_CAM_DIST
			target_dist_b = SPLIT_CAM_DIST
		else:
			var sum_pos: Vector3 = Vector3.ZERO
			var max_pair_dist: float = player_distance
			for t: Node3D in valid:
				sum_pos += t.global_position
			var midpoint: Vector3 = sum_pos / float(valid.size())
			for i: int in range(valid.size()):
				for j: int in range(i + 1, valid.size()):
					var d: float = valid[i].global_position.distance_to(valid[j].global_position)
					if d > max_pair_dist:
						max_pair_dist = d
			target_focus_a = midpoint + Vector3(0.0, TARGET_HEIGHT_OFFSET, 0.0)
			target_focus_b = p2_pos + Vector3(0.0, TARGET_HEIGHT_OFFSET, 0.0)
			var zoom_t: float = clampf((max_pair_dist - 2.0) / maxf(0.1, SPLIT_DISTANCE - 2.0), 0.0, 1.0)
			target_dist_a = lerpf(MIN_DIST, MAX_DIST, zoom_t)
	elif valid.size() == 1:
		player_distance = 0.0
		is_split = false
		target_focus_a = valid[0].global_position + Vector3(0.0, TARGET_HEIGHT_OFFSET, 0.0)
		target_focus_b = target_focus_a
		target_dist_a = SOLO_CAM_DIST
	else:
		player_distance = 0.0
		is_split = false

	if not _has_snapped and not valid.is_empty():
		focus_a = target_focus_a
		focus_b = target_focus_b
		current_distance = target_dist_a
		current_distance_b = target_dist_b
		split_blend = 1.0 if is_split else 0.0
		_has_snapped = true
	elif delta > 0.0:
		var pos_alpha: float = 1.0 - exp(-POS_DAMP_SPEED * delta)
		var zoom_alpha: float = 1.0 - exp(-ZOOM_DAMP_SPEED * delta)
		var split_alpha: float = 1.0 - exp(-SPLIT_DAMP_SPEED * delta)
		focus_a = focus_a.lerp(target_focus_a, pos_alpha)
		focus_b = focus_b.lerp(target_focus_b, pos_alpha)
		current_distance = lerpf(current_distance, target_dist_a, zoom_alpha)
		current_distance_b = lerpf(current_distance_b, target_dist_b, zoom_alpha)
		var target_blend: float = 1.0 if is_split else 0.0
		split_blend = lerpf(split_blend, target_blend, split_alpha)
		if absf(split_blend - target_blend) < 0.002:
			split_blend = target_blend
	else:
		# Zero-delta immediate sync (for setup or instant snap)
		var target_blend: float = 1.0 if is_split else 0.0
		if _has_snapped:
			split_blend = target_blend

	_apply_split_layout()
	var shake_offset: Vector3 = _update_shake(delta)
	_apply_camera_transforms(shake_offset)


func _apply_split_layout() -> void:
	var split_active_or_blending: bool = is_split or split_blend > 0.005
	var divider_x: float = lerpf(1.0, 0.5, split_blend)

	container_a.anchor_left = 0.0
	container_a.anchor_top = 0.0
	container_a.anchor_right = divider_x
	container_a.anchor_bottom = 1.0

	container_b.anchor_left = divider_x
	container_b.anchor_top = 0.0
	container_b.anchor_right = 1.0
	container_b.anchor_bottom = 1.0

	if split_active_or_blending:
		container_b.visible = true
		viewport_b.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	else:
		container_b.visible = false
		viewport_b.render_target_update_mode = SubViewport.UPDATE_DISABLED

	if _divider_line != null:
		_divider_line.visible = split_blend > 0.01
		_divider_line.anchor_left = divider_x
		_divider_line.anchor_right = divider_x
		_divider_line.modulate.a = split_blend

	if _split_badge_a != null and _split_badge_b != null:
		var badge_visible: bool = split_blend > 0.05
		_split_badge_a.visible = badge_visible
		_split_badge_b.visible = badge_visible
		_split_badge_a.modulate.a = split_blend
		_split_badge_b.modulate.a = split_blend


func _apply_camera_transforms(shake_offset: Vector3) -> void:
	var cam_a_pos: Vector3 = focus_a + _offset_dir * current_distance + shake_offset
	camera_a.global_transform = Transform3D(_fixed_basis, cam_a_pos)

	var cam_b_pos: Vector3 = focus_b + _offset_dir * current_distance_b + shake_offset
	camera_b.global_transform = Transform3D(_fixed_basis, cam_b_pos)


func _on_camera_shake_requested(intensity: float, duration: float) -> void:
	var scale_factor: float = SettingsManager.screen_shake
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


func project_world_to_screen(world_pos: Vector3, preferred_player_index: int = 0) -> Dictionary:
	_ensure_setup()

	var use_b: bool = false
	if is_split or split_blend >= 0.5:
		if preferred_player_index == 1:
			use_b = true
		elif preferred_player_index < 0:
			var d_a: float = world_pos.distance_squared_to(focus_a)
			var d_b: float = world_pos.distance_squared_to(focus_b)
			use_b = d_b < d_a

	var cam: Camera3D = camera_b if use_b else camera_a
	var vp: SubViewport = viewport_b if use_b else viewport_a
	var container: SubViewportContainer = container_b if use_b else container_a

	if cam == null or vp == null or container == null:
		return {"visible": false, "screen_pos": Vector2.ZERO}

	if cam.is_position_behind(world_pos):
		return {"visible": false, "screen_pos": Vector2.ZERO}

	var vp_pos: Vector2 = cam.unproject_position(world_pos)
	var vp_size: Vector2 = Vector2(vp.size)
	var cont_size: Vector2 = container.size
	var cont_pos: Vector2 = container.position

	# Headless or pre-layout fallback using rig/expected bounds
	if cont_size.x <= 1.0 or cont_size.y <= 1.0:
		var fallback_total: Vector2 = size if size.x > 1.0 else Vector2(1280.0, 720.0)
		var divider_x: float = lerpf(1.0, 0.5, split_blend)
		if use_b:
			cont_pos = Vector2(fallback_total.x * divider_x, 0.0)
			cont_size = Vector2(fallback_total.x * (1.0 - divider_x), fallback_total.y)
		else:
			cont_pos = Vector2.ZERO
			cont_size = Vector2(fallback_total.x * divider_x, fallback_total.y)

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
