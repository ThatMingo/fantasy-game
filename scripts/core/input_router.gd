extends Node
## Controller-first input router driven by project.godot InputMap actions,
## supporting 1-4 Local Couch Play controllers + P1/P2 keyboard fallbacks,
## Tap-Dodge / Hold-Sprint (Hold or Toggle), 120ms Ability Synergy window,
## active controller prompt-family detection (PlayStation / Xbox / Steam /
## Keyboard), solo zoom, Map, and Select+Start / F12 Debug Menu combos.

enum PromptFamily {
	PLAYSTATION,
	XBOX,
	STEAM,
	KEYBOARD,
}

signal prompt_family_changed(new_family: int)
signal debug_menu_requested()
signal map_requested(player_id: int)
signal zoom_step_requested(delta_zoom: float)

const SPRINT_HOLD_THRESHOLD: float = 0.18
const SYNERGY_WINDOW_SECONDS: float = 0.12

# player_id (int) -> PlayerInputFrame
var _current_frames: Dictionary = {}
var _injected_frames: Dictionary = {}
var _seq_counters: Dictionary = {}

# Per-player edge and hold tracking
var _prev_buttons: Dictionary = {}
var _dodge_hold_times: Dictionary = {}
var _dodge_sprint_triggered: Dictionary = {}
var _sprint_toggled: Dictionary = {}
var _ab1_pending_timer: Dictionary = {}
var _ab2_pending_timer: Dictionary = {}
var _heavy_just_pressed: Dictionary = {}

# Right-Shift distinction for P2 keyboard fallback
var _right_shift_held: bool = false
var _prev_ff_combo_held: bool = false
var _prev_debug_combo_held: bool = false
var _prev_zoom_in_held: bool = false
var _prev_zoom_out_held: bool = false

var _active_prompt_family: PromptFamily = PromptFamily.KEYBOARD
var _prompt_family_override: int = -1
var _ui_blocking_gameplay: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for pid: int in range(4):
		_init_player_state(pid)
	if not Input.joy_connection_changed.is_connected(_on_joy_connection_changed):
		Input.joy_connection_changed.connect(_on_joy_connection_changed)
	_refresh_initial_prompt_family()


func _exit_tree() -> void:
	if Input.joy_connection_changed.is_connected(_on_joy_connection_changed):
		Input.joy_connection_changed.disconnect(_on_joy_connection_changed)


func _init_player_state(player_id: int) -> void:
	_current_frames[player_id] = PlayerInputFrame.new()
	_seq_counters[player_id] = 0
	_prev_buttons[player_id] = {}
	_dodge_hold_times[player_id] = 0.0
	_dodge_sprint_triggered[player_id] = false
	_sprint_toggled[player_id] = false
	_ab1_pending_timer[player_id] = 0.0
	_ab2_pending_timer[player_id] = 0.0
	_heavy_just_pressed[player_id] = false


func _on_joy_connection_changed(device: int, connected: bool) -> void:
	if connected:
		_set_prompt_family(_detect_joypad_family(device))
	else:
		_refresh_initial_prompt_family()


func _refresh_initial_prompt_family() -> void:
	var joypads: Array[int] = Input.get_connected_joypads()
	if not joypads.is_empty():
		_set_prompt_family(_detect_joypad_family(joypads[0]))
	else:
		_set_prompt_family(PromptFamily.KEYBOARD)


func _detect_joypad_family(joy_id: int) -> PromptFamily:
	var jname: String = Input.get_joy_name(joy_id).to_lower()
	var guid: String = Input.get_joy_guid(joy_id).to_lower()
	if (
		"dualsense" in jname
		or "dualshock" in jname
		or "playstation" in jname
		or "ps5" in jname
		or "ps4" in jname
		or "sony" in jname
		or "wireless controller" in jname
		or "054c" in guid
	):
		return PromptFamily.PLAYSTATION
	if "steam" in jname or "valve" in jname or "deck" in jname or "28de" in guid:
		return PromptFamily.STEAM
	if "xbox" in jname or "xinput" in jname or "microsoft" in jname or "045e" in guid:
		return PromptFamily.XBOX
	return PromptFamily.PLAYSTATION


func _set_prompt_family(family: PromptFamily) -> void:
	if _prompt_family_override >= 0:
		return
	if _active_prompt_family == family:
		return
	_active_prompt_family = family
	prompt_family_changed.emit(int(family))


func get_prompt_family() -> PromptFamily:
	if _prompt_family_override >= 0:
		return _prompt_family_override as PromptFamily
	return _active_prompt_family


func get_prompt_family_name() -> String:
	match get_prompt_family():
		PromptFamily.PLAYSTATION:
			return "PlayStation"
		PromptFamily.XBOX:
			return "Xbox"
		PromptFamily.STEAM:
			return "Steam"
		_:
			return "Keyboard"


func set_prompt_family_override(family: PromptFamily) -> void:
	_prompt_family_override = int(family)
	prompt_family_changed.emit(_prompt_family_override)


func clear_prompt_family_override() -> void:
	_prompt_family_override = -1
	_refresh_initial_prompt_family()
	prompt_family_changed.emit(int(_active_prompt_family))


func set_ui_blocking_gameplay(blocked: bool) -> void:
	_ui_blocking_gameplay = blocked


func is_gameplay_input_blocked() -> bool:
	return _ui_blocking_gameplay


func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key_ev: InputEventKey = event as InputEventKey
		if key_ev.keycode == KEY_SHIFT and key_ev.location == KEY_LOCATION_RIGHT:
			_right_shift_held = key_ev.pressed
		if key_ev.pressed and not key_ev.echo:
			_set_prompt_family(PromptFamily.KEYBOARD)
	elif event is InputEventMouseButton:
		var mb_ev: InputEventMouseButton = event as InputEventMouseButton
		if mb_ev.pressed:
			_set_prompt_family(PromptFamily.KEYBOARD)
	elif event is InputEventJoypadButton:
		var jb_ev: InputEventJoypadButton = event as InputEventJoypadButton
		if jb_ev.pressed:
			_set_prompt_family(_detect_joypad_family(jb_ev.device))
	elif event is InputEventJoypadMotion:
		var jm_ev: InputEventJoypadMotion = event as InputEventJoypadMotion
		if absf(jm_ev.axis_value) > 0.35:
			_set_prompt_family(_detect_joypad_family(jm_ev.device))


func _physics_process(delta: float) -> void:
	_poll_global_shortcuts()
	for profile: CoopSession.PlayerProfile in CoopSession.get_local_players():
		var pid: int = profile.player_id
		if not _current_frames.has(pid):
			_init_player_state(pid)
		if _ui_blocking_gameplay:
			_clear_live_button_edges(pid)
			var neutral: PlayerInputFrame = PlayerInputFrame.new()
			neutral.player_id = pid
			_current_frames[pid] = neutral
			_heavy_just_pressed[pid] = false
		else:
			_current_frames[pid] = _poll_local_player(pid, profile.local_slot, delta)


func _clear_live_button_edges(player_id: int) -> void:
	_prev_buttons[player_id] = {}
	_dodge_hold_times[player_id] = 0.0
	_dodge_sprint_triggered[player_id] = false
	_ab1_pending_timer[player_id] = 0.0
	_ab2_pending_timer[player_id] = 0.0


func _poll_global_shortcuts() -> void:
	var joypads: Array[int] = Input.get_connected_joypads()

	# 1. Debug menu: Select/Back/Touchpad + Start held together OR F12 (debug_menu)
	var debug_combo: bool = _is_inputmap_action_pressed("debug_menu", true)
	if not debug_combo:
		for joy_id: int in joypads:
			var select_held: bool = Input.is_joy_button_pressed(joy_id, JOY_BUTTON_BACK) or Input.is_joy_button_pressed(joy_id, JOY_BUTTON_MISC1)
			var start_held: bool = Input.is_joy_button_pressed(joy_id, JOY_BUTTON_START)
			if select_held and start_held:
				debug_combo = true
				break
	if debug_combo and not _prev_debug_combo_held:
		debug_menu_requested.emit()
	_prev_debug_combo_held = debug_combo

	# 2. Fast-forward Day/Night: T (fast_forward_time) or L3 + R3
	var t_held: bool = _is_inputmap_action_pressed("fast_forward_time", true)
	var stick_combo_held: bool = false
	for joy_id: int in joypads:
		if Input.is_joy_button_pressed(joy_id, JOY_BUTTON_LEFT_STICK) and Input.is_joy_button_pressed(joy_id, JOY_BUTTON_RIGHT_STICK):
			stick_combo_held = true
			break
	var ff_combo_now: bool = t_held or stick_combo_held
	if ff_combo_now and not _prev_ff_combo_held:
		WorldState.toggle_fast_forward()
	_prev_ff_combo_held = ff_combo_now

	# 3. Solo Zoom In / Zoom Out (when not holding L3+R3 together and not blocked by UI)
	if not _ui_blocking_gameplay and not stick_combo_held:
		var zin_held: bool = _is_inputmap_action_pressed("zoom_in", joypads.size() <= 1)
		var zout_held: bool = _is_inputmap_action_pressed("zoom_out", joypads.size() <= 1)
		if zin_held and not _prev_zoom_in_held and not zout_held:
			zoom_step_requested.emit(-2.0)
		elif zout_held and not _prev_zoom_out_held and not zin_held:
			zoom_step_requested.emit(2.0)
		_prev_zoom_in_held = zin_held
		_prev_zoom_out_held = zout_held
	else:
		_prev_zoom_in_held = false
		_prev_zoom_out_held = false


func _get_joypad_for_slot(local_slot: int) -> int:
	var joypads: Array[int] = Input.get_connected_joypads()
	if local_slot >= 0 and local_slot < joypads.size():
		return joypads[local_slot]
	return -1


func _poll_local_player(player_id: int, local_slot: int, delta: float) -> PlayerInputFrame:
	var frame: PlayerInputFrame = PlayerInputFrame.new()
	frame.player_id = player_id
	var next_seq: int = int(_seq_counters.get(player_id, 0)) + 1
	_seq_counters[player_id] = next_seq
	frame.seq = next_seq

	var joypads: Array[int] = Input.get_connected_joypads()
	var joy_id: int = _get_joypad_for_slot(local_slot)
	var deadzone: float = SettingsManager.stick_deadzone
	var allow_global_action: bool = (local_slot == 0 and joypads.size() <= 1)

	var move_vec: Vector2 = Vector2.ZERO
	var aim_vec: Vector2 = Vector2.ZERO

	if joy_id >= 0:
		var lx: float = Input.get_joy_axis(joy_id, JOY_AXIS_LEFT_X)
		var ly: float = Input.get_joy_axis(joy_id, JOY_AXIS_LEFT_Y)
		var raw_move: Vector2 = Vector2(lx, ly)
		if raw_move.length() > deadzone:
			var scaled: float = (raw_move.length() - deadzone) / maxf(0.001, 1.0 - deadzone)
			move_vec += raw_move.normalized() * clampf(scaled, 0.0, 1.0)

		var rx: float = Input.get_joy_axis(joy_id, JOY_AXIS_RIGHT_X)
		var ry: float = Input.get_joy_axis(joy_id, JOY_AXIS_RIGHT_Y)
		var raw_aim: Vector2 = Vector2(rx, ry)
		if raw_aim.length() > deadzone:
			aim_vec = raw_aim.normalized()

	# InputMap keyboard (for P1) or synthetic InputMap actions (single-joypad/test)
	if local_slot == 0:
		var kb_move: Vector2 = _read_inputmap_move_vector(allow_global_action)
		if kb_move.length_squared() > 0.0:
			move_vec = (move_vec + kb_move.normalized()).limit_length(1.0)
		var im_aim: Vector2 = _read_inputmap_aim_vector(allow_global_action)
		if im_aim.length_squared() > 0.0 and aim_vec.length_squared() == 0.0:
			aim_vec = im_aim.normalized()
	elif local_slot == 1:
		var p2_move: Vector2 = Vector2.ZERO
		if Input.is_key_pressed(KEY_LEFT):
			p2_move.x -= 1.0
		if Input.is_key_pressed(KEY_RIGHT):
			p2_move.x += 1.0
		if Input.is_key_pressed(KEY_UP):
			p2_move.y -= 1.0
		if Input.is_key_pressed(KEY_DOWN):
			p2_move.y += 1.0
		if p2_move.length_squared() > 0.0:
			move_vec = (move_vec + p2_move.normalized()).limit_length(1.0)

	frame.move_axis = move_vec
	if aim_vec.length_squared() > 0.0:
		frame.aim_axis = aim_vec
	elif move_vec.length_squared() > 0.0:
		frame.aim_axis = move_vec.normalized()

	# Raw held button states driven by InputMap (and P2 keyboard fallback)
	var attack_held: bool = _is_action_held(local_slot, joy_id, "attack", allow_global_action)
	var heavy_held: bool = _is_action_held(local_slot, joy_id, "heavy_attack", allow_global_action)
	var dodge_held: bool = _is_action_held(local_slot, joy_id, "dodge", allow_global_action)
	var block_held: bool = _is_action_held(local_slot, joy_id, "block", allow_global_action)
	var ab1_held: bool = _is_action_held(local_slot, joy_id, "ability_1", allow_global_action)
	var ab2_held: bool = _is_action_held(local_slot, joy_id, "ability_2", allow_global_action)
	var interact_held: bool = _is_action_held(local_slot, joy_id, "interact", allow_global_action)
	var potion_held: bool = _is_action_held(local_slot, joy_id, "potion", allow_global_action)
	var drop_held: bool = _is_action_held(local_slot, joy_id, "drop_item", allow_global_action)
	var switch_held: bool = _is_action_held(local_slot, joy_id, "weapon_switch", allow_global_action)
	var pause_held: bool = _is_action_held(local_slot, joy_id, "pause", allow_global_action)
	var map_held: bool = _is_action_held(local_slot, joy_id, "map", allow_global_action)

	# Suppress pause/map when Select+Start debug combo is held on this controller
	if pause_held and map_held:
		pause_held = false
		map_held = false

	var prev: Dictionary = _prev_buttons.get(player_id, {}) as Dictionary
	var prev_attack: bool = bool(prev.get("attack", false))
	var prev_heavy: bool = bool(prev.get("heavy_attack", false))
	var prev_dodge: bool = bool(prev.get("dodge", false))
	var prev_block: bool = bool(prev.get("block", false))
	var prev_ab1: bool = bool(prev.get("ability_1", false))
	var prev_ab2: bool = bool(prev.get("ability_2", false))
	var prev_interact: bool = bool(prev.get("interact", false))
	var prev_potion: bool = bool(prev.get("potion", false))
	var prev_drop: bool = bool(prev.get("drop_item", false))
	var prev_switch: bool = bool(prev.get("weapon_switch", false))
	var prev_pause: bool = bool(prev.get("pause", false))
	var prev_map: bool = bool(prev.get("map", false))

	frame.attack_pressed = attack_held
	frame.attack_just_pressed = attack_held and not prev_attack
	_heavy_just_pressed[player_id] = heavy_held and not prev_heavy
	frame.dodge_held = dodge_held
	frame.block_held = block_held
	frame.block_just_pressed = block_held and not prev_block
	frame.interact_held = interact_held
	frame.interact_just_pressed = interact_held and not prev_interact
	frame.potion_just_pressed = potion_held and not prev_potion
	frame.drop_item_just_pressed = drop_held and not prev_drop
	frame.weapon_switch_just_pressed = switch_held and not prev_switch
	frame.pause_just_pressed = pause_held and not prev_pause

	if map_held and not prev_map and not _prev_debug_combo_held:
		map_requested.emit(player_id)

	# Tap Dodge = dodge; Hold Dodge while moving = sprint (0 stamina)
	var is_moving: bool = move_vec.length() > 0.1
	var hold_time: float = float(_dodge_hold_times.get(player_id, 0.0))
	var sprint_trig: bool = bool(_dodge_sprint_triggered.get(player_id, false))
	var toggled: bool = bool(_sprint_toggled.get(player_id, false))

	if dodge_held:
		hold_time += delta
		if SettingsManager.sprint_mode == Terms.SprintMode.HOLD:
			if hold_time >= SPRINT_HOLD_THRESHOLD and is_moving:
				sprint_trig = true
		else:
			if hold_time >= SPRINT_HOLD_THRESHOLD and not sprint_trig:
				sprint_trig = true
				toggled = not toggled
	else:
		if prev_dodge and not sprint_trig and hold_time < SPRINT_HOLD_THRESHOLD:
			frame.dodge_just_pressed = true
		hold_time = 0.0
		sprint_trig = false

	_dodge_hold_times[player_id] = hold_time
	_dodge_sprint_triggered[player_id] = sprint_trig
	_sprint_toggled[player_id] = toggled

	if SettingsManager.sprint_mode == Terms.SprintMode.HOLD:
		frame.sprint_active = dodge_held and hold_time >= SPRINT_HOLD_THRESHOLD and is_moving
	else:
		frame.sprint_active = toggled and is_moving

	# Simultaneous Ability 1 + Ability 2 (~120ms window) triggers synergy_just_pressed
	var ab1_just: bool = ab1_held and not prev_ab1
	var ab2_just: bool = ab2_held and not prev_ab2
	var t1: float = float(_ab1_pending_timer.get(player_id, 0.0))
	var t2: float = float(_ab2_pending_timer.get(player_id, 0.0))

	if ab1_just:
		t1 = SYNERGY_WINDOW_SECONDS
	if ab2_just:
		t2 = SYNERGY_WINDOW_SECONDS

	if t1 > 0.0 and t2 > 0.0:
		frame.synergy_just_pressed = true
		t1 = 0.0
		t2 = 0.0
	else:
		if t1 > 0.0:
			t1 -= delta
			if t1 <= 0.0:
				frame.ability_1_just_pressed = true
				t1 = 0.0
		if t2 > 0.0:
			t2 -= delta
			if t2 <= 0.0:
				frame.ability_2_just_pressed = true
				t2 = 0.0

	_ab1_pending_timer[player_id] = t1
	_ab2_pending_timer[player_id] = t2

	_prev_buttons[player_id] = {
		"attack": attack_held,
		"heavy_attack": heavy_held,
		"dodge": dodge_held,
		"block": block_held,
		"ability_1": ab1_held,
		"ability_2": ab2_held,
		"interact": interact_held,
		"potion": potion_held,
		"drop_item": drop_held,
		"weapon_switch": switch_held,
		"pause": pause_held,
		"map": map_held,
	}

	return frame


func _read_inputmap_move_vector(allow_global_action: bool) -> Vector2:
	if allow_global_action:
		return Input.get_vector("move_left", "move_right", "move_up", "move_down", SettingsManager.stick_deadzone)
	var v: Vector2 = Vector2.ZERO
	if _is_inputmap_key_held("move_left"):
		v.x -= 1.0
	if _is_inputmap_key_held("move_right"):
		v.x += 1.0
	if _is_inputmap_key_held("move_up"):
		v.y -= 1.0
	if _is_inputmap_key_held("move_down"):
		v.y += 1.0
	return v


func _read_inputmap_aim_vector(allow_global_action: bool) -> Vector2:
	if allow_global_action:
		return Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down", SettingsManager.stick_deadzone)
	return Vector2.ZERO


func _is_inputmap_key_held(action_name: String) -> bool:
	if not InputMap.has_action(action_name):
		return false
	for ev: InputEvent in InputMap.action_get_events(action_name):
		if ev is InputEventKey:
			var kev: InputEventKey = ev as InputEventKey
			var code: Key = kev.physical_keycode if kev.physical_keycode != KEY_NONE else kev.keycode
			if code != KEY_NONE and Input.is_key_pressed(code):
				return true
	return false


func _is_inputmap_action_pressed(action_name: String, allow_global_action: bool) -> bool:
	if not InputMap.has_action(action_name):
		return false
	if allow_global_action and Input.is_action_pressed(action_name):
		return true
	return _is_inputmap_key_held(action_name)


func _is_joypad_action_pressed(joy_id: int, action_name: String) -> bool:
	if joy_id < 0 or not InputMap.has_action(action_name):
		return false
	for ev: InputEvent in InputMap.action_get_events(action_name):
		if ev is InputEventJoypadButton:
			var jb: InputEventJoypadButton = ev as InputEventJoypadButton
			if Input.is_joy_button_pressed(joy_id, jb.button_index):
				return true
		elif ev is InputEventJoypadMotion:
			var jm: InputEventJoypadMotion = ev as InputEventJoypadMotion
			var axis_val: float = Input.get_joy_axis(joy_id, jm.axis)
			if jm.axis_value > 0.0 and axis_val > 0.5:
				return true
			if jm.axis_value < 0.0 and axis_val < -0.5:
				return true
	return false


func _is_action_held(local_slot: int, joy_id: int, action: String, allow_global_action: bool) -> bool:
	# 1. InputMap-driven per-controller check (PlayStation / Xbox / Steam Deck)
	if _is_joypad_action_pressed(joy_id, action):
		return true

	# 2. P1 InputMap keyboard / global InputMap actions
	if local_slot == 0:
		return _is_inputmap_action_pressed(action, allow_global_action)

	# 3. P2 keyboard fallback for Local Couch Play on a single keyboard
	if local_slot == 1:
		match action:
			"attack":
				return Input.is_key_pressed(KEY_K)
			"heavy_attack":
				return Input.is_key_pressed(KEY_PERIOD)
			"dodge":
				return _right_shift_held
			"block":
				return Input.is_key_pressed(KEY_I)
			"ability_1":
				return Input.is_key_pressed(KEY_U)
			"ability_2":
				return Input.is_key_pressed(KEY_O)
			"interact":
				return Input.is_key_pressed(KEY_ENTER) or Input.is_key_pressed(KEY_KP_ENTER)
			"potion":
				return Input.is_key_pressed(KEY_P)
			"weapon_switch":
				return Input.is_key_pressed(KEY_N)
			"drop_item":
				return Input.is_key_pressed(KEY_SLASH)
			"pause", "map":
				return false
	return false


func is_heavy_attack_just_pressed(player_id: int) -> bool:
	return bool(_heavy_just_pressed.get(player_id, false))


func inject_input_frame(player_id: int, frame: PlayerInputFrame) -> void:
	if frame == null:
		return
	var copy: PlayerInputFrame = frame.duplicate_frame()
	copy.player_id = player_id
	_injected_frames[player_id] = copy


func clear_injected_frames(player_id: int = -1) -> void:
	if player_id < 0:
		_injected_frames.clear()
	else:
		_injected_frames.erase(player_id)


func get_input_frame(player_id: int) -> PlayerInputFrame:
	if _injected_frames.has(player_id):
		var injected: PlayerInputFrame = _injected_frames[player_id]
		return injected
	if _current_frames.has(player_id):
		var current: PlayerInputFrame = _current_frames[player_id]
		return current
	var empty: PlayerInputFrame = PlayerInputFrame.new()
	empty.player_id = player_id
	return empty
