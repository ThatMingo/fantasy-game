extends Node
## Controller-first, per-device input router supporting 1-4 Local Couch Play
## controllers + desktop keyboard fallback, strict Gameplay vs UI input context
## separation, Tap-Dodge / Hold-Sprint (Hold or Toggle), 120ms Ability Synergy
## window, per-player automatic button glyph detection (PlayStation / Xbox /
## Steam / Keyboard) with Settings overrides, unassigned Couch Join detection,
## solo zoom, Map, and Debug Menu combos.

enum PromptFamily {
	PLAYSTATION,
	XBOX,
	STEAM,
	KEYBOARD,
}

enum InputContext {
	GAMEPLAY,
	PERSONAL_UI,
	GLOBAL_UI,
}

signal prompt_family_changed(new_family: int)
signal player_prompt_family_changed(player_id: int, new_family: int)
signal device_prompt_family_changed(device_id: int, new_family: int)
signal debug_menu_requested()
signal map_requested(player_id: int)
signal pause_requested(player_id: int)
signal open_inventory_requested(player_id: int)
signal open_character_requested(player_id: int)
signal open_abilities_requested(player_id: int)
signal zoom_step_requested(delta_zoom: float)
signal unassigned_join_requested(device_id: int)
signal personal_ui_action(owner_id: int, is_device_owner: bool, action: String)

const DEVICE_NONE: int = -1
const DEVICE_KEYBOARD: int = -2

const SPRINT_HOLD_THRESHOLD: float = 0.18
const SYNERGY_WINDOW_SECONDS: float = 0.12
const UI_REPEAT_INITIAL: float = 0.34
const UI_REPEAT_INTERVAL: float = 0.12
const STICK_UI_THRESHOLD: float = 0.55
const TRIGGER_THRESHOLD: float = 0.50
const JOY_BUTTON_TOUCHPAD_INDEX: int = 20

# player_id (int) -> PlayerInputFrame
var _current_frames: Dictionary = {}
var _injected_frames: Dictionary = {}
var _seq_counters: Dictionary = {}

# Per-player device assignment: player_id (int) -> device_id (int >= 0, DEVICE_KEYBOARD, or DEVICE_NONE)
var _player_devices: Dictionary = {}
var _known_joypads: Dictionary = {}

# Per-device raw input tracking (merges hardware polling + InputEvent injection for tests/MCP)
var _device_buttons: Dictionary = {}
var _device_button_queued_press: Dictionary = {}
var _device_axes: Dictionary = {}
var _latched_buttons: Dictionary = {}
var _latched_axes: Dictionary = {}
var _latched_keys: Dictionary = {}
var _synthetic_actions: Dictionary = {}
var _synthetic_actions_queued: Dictionary = {}

# Input context state
var _global_ui_active: bool = false
var _personal_ui_players: Dictionary = {} # player_id (int) -> true
var _personal_ui_devices: Dictionary = {} # device_id (int) -> true
var _ui_nav_dir: Dictionary = {} # device_id (int) -> String ("ui_up"/"ui_down"/"ui_left"/"ui_right"/"")
var _ui_nav_timer: Dictionary = {} # device_id (int) -> float

# Per-player edge and hold tracking
var _prev_buttons: Dictionary = {}
var _dodge_hold_times: Dictionary = {}
var _dodge_sprint_triggered: Dictionary = {}
var _sprint_toggled: Dictionary = {}
var _ab1_pending_timer: Dictionary = {}
var _ab2_pending_timer: Dictionary = {}
var _heavy_just_pressed: Dictionary = {}

# Keyboard & shortcut state
var _right_shift_held: bool = false
var _prev_ff_combo_held: bool = false
var _prev_debug_combo_held: bool = false
var _prev_zoom_in_held: bool = false
var _prev_zoom_out_held: bool = false

# Per-player & per-device glyph family detection
var _active_prompt_family: PromptFamily = PromptFamily.KEYBOARD
var _device_family_hints: Dictionary = {} # device_id -> PromptFamily (optional test/mock hint)
var _device_detected_family: Dictionary = {} # device_id -> PromptFamily
var _player_detected_family: Dictionary = {} # player_id -> PromptFamily
var _last_emitted_player_family: Dictionary = {} # player_id -> PromptFamily


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for pid: int in range(4):
		_init_player_state(pid)
	if not Input.joy_connection_changed.is_connected(_on_joy_connection_changed):
		Input.joy_connection_changed.connect(_on_joy_connection_changed)
	if not SettingsManager.settings_changed.is_connected(_on_settings_changed):
		SettingsManager.settings_changed.connect(_on_settings_changed)
	sync_player_devices_with_session()
	_refresh_initial_prompt_family()


func _exit_tree() -> void:
	if Input.joy_connection_changed.is_connected(_on_joy_connection_changed):
		Input.joy_connection_changed.disconnect(_on_joy_connection_changed)
	if SettingsManager.settings_changed.is_connected(_on_settings_changed):
		SettingsManager.settings_changed.disconnect(_on_settings_changed)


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
		_known_joypads[device] = true
		var fam: PromptFamily = _detect_joypad_family(device)
		_set_device_detected_family(device, fam)
		var owner_pid: int = get_player_for_device(device)
		if owner_pid >= 0:
			_set_player_detected_family(owner_pid, fam)
		elif get_player_device(0) == DEVICE_KEYBOARD and CoopSession.get_local_players().size() <= 1:
			assign_device_to_player(0, device)
	else:
		_device_buttons.erase(device)
		_device_button_queued_press.erase(device)
		_device_axes.erase(device)
		_latched_buttons.erase(device)
		_latched_axes.erase(device)
		_ui_nav_dir.erase(device)
		_ui_nav_timer.erase(device)
		var owner_pid: int = get_player_for_device(device)
		if owner_pid == 0:
			_player_devices[0] = DEVICE_KEYBOARD
			_set_player_detected_family(0, PromptFamily.KEYBOARD)
		elif owner_pid > 0:
			_player_devices[owner_pid] = DEVICE_NONE
		_refresh_initial_prompt_family()


func _on_settings_changed() -> void:
	_emit_changed_player_families()


func _refresh_initial_prompt_family() -> void:
	var joypads: Array[int] = Input.get_connected_joypads()
	for joy_id: int in joypads:
		_known_joypads[joy_id] = true
		_set_device_detected_family(joy_id, _detect_joypad_family(joy_id))
	var p0_dev: int = get_player_device(0)
	if p0_dev >= 0:
		_set_player_detected_family(0, _detect_joypad_family(p0_dev))
	elif not joypads.is_empty():
		_set_player_detected_family(0, _detect_joypad_family(joypads[0]))
	else:
		_set_player_detected_family(0, PromptFamily.KEYBOARD)


# ------------------------------------------------------------------
# Per-player device assignment
# ------------------------------------------------------------------

func assign_device_to_player(player_id: int, device_id: int) -> void:
	if not _current_frames.has(player_id):
		_init_player_state(player_id)
	if device_id >= 0:
		_known_joypads[device_id] = true
		# Unbind this joypad from any other player
		var keys: Array = _player_devices.keys()
		for k: Variant in keys:
			var other_pid: int = int(k)
			if other_pid != player_id and int(_player_devices[other_pid]) == device_id:
				_player_devices[other_pid] = DEVICE_NONE
	_player_devices[player_id] = device_id
	if device_id >= 0:
		var fam: PromptFamily = _detect_joypad_family(device_id)
		_set_device_detected_family(device_id, fam)
		_set_player_detected_family(player_id, fam)
	elif device_id == DEVICE_KEYBOARD:
		_set_player_detected_family(player_id, PromptFamily.KEYBOARD)


func unassign_player_device(player_id: int) -> void:
	var dev: int = get_player_device(player_id)
	_player_devices.erase(player_id)
	_personal_ui_players.erase(player_id)
	if dev >= 0:
		_latch_device_inputs(dev)
		_ui_nav_dir.erase(dev)
		_ui_nav_timer.erase(dev)


func get_player_device(player_id: int) -> int:
	return int(_player_devices.get(player_id, DEVICE_NONE))


func get_player_for_device(device_id: int) -> int:
	if device_id < 0:
		return -1
	for prof: CoopSession.PlayerProfile in CoopSession.get_local_players():
		if int(_player_devices.get(prof.player_id, DEVICE_NONE)) == device_id:
			return prof.player_id
	return -1


func is_device_assigned(device_id: int) -> bool:
	return get_player_for_device(device_id) >= 0


func sync_player_devices_with_session() -> void:
	var locals: Array[CoopSession.PlayerProfile] = CoopSession.get_local_players()
	var active_ids: Dictionary = {}
	for p: CoopSession.PlayerProfile in locals:
		active_ids[p.player_id] = true
		if not _current_frames.has(p.player_id):
			_init_player_state(p.player_id)

	var stale_pids: Array[int] = []
	for k: Variant in _player_devices.keys():
		var pid: int = int(k)
		if not active_ids.has(pid):
			stale_pids.append(pid)
	for pid: int in stale_pids:
		_player_devices.erase(pid)
		_personal_ui_players.erase(pid)

	var connected: Array[int] = Input.get_connected_joypads()
	for cid: int in connected:
		_known_joypads[cid] = true

	var used_devices: Dictionary = {}
	for p: CoopSession.PlayerProfile in locals:
		var dev: int = int(_player_devices.get(p.player_id, DEVICE_NONE))
		if dev >= 0 and (connected.has(dev) or _known_joypads.has(dev)):
			used_devices[dev] = true

	for p: CoopSession.PlayerProfile in locals:
		var dev: int = int(_player_devices.get(p.player_id, DEVICE_NONE))
		if dev >= 0 and (connected.has(dev) or _known_joypads.has(dev)):
			continue
		if dev == DEVICE_KEYBOARD and p.local_slot == 0:
			continue
		var picked: int = DEVICE_NONE
		for cid: int in connected:
			if not used_devices.has(cid):
				picked = cid
				used_devices[cid] = true
				break
		if picked >= 0:
			assign_device_to_player(p.player_id, picked)
		elif p.local_slot == 0:
			assign_device_to_player(p.player_id, DEVICE_KEYBOARD)
		else:
			_player_devices[p.player_id] = DEVICE_NONE


# ------------------------------------------------------------------
# Per-player & per-device glyph family detection
# ------------------------------------------------------------------

func set_device_family_hint(device_id: int, family: PromptFamily) -> void:
	_device_family_hints[device_id] = family
	_set_device_detected_family(device_id, family)
	var owner_pid: int = get_player_for_device(device_id)
	if owner_pid >= 0:
		_set_player_detected_family(owner_pid, family)


func clear_device_family_hints() -> void:
	_device_family_hints.clear()


func _detect_joypad_family(joy_id: int) -> PromptFamily:
	if _device_family_hints.has(joy_id):
		return int(_device_family_hints[joy_id]) as PromptFamily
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
	# Default controller glyphs to PlayStation (DualSense-first)
	return PromptFamily.PLAYSTATION


func _set_device_detected_family(device_id: int, family: PromptFamily) -> void:
	var prev: int = int(_device_detected_family.get(device_id, -1))
	_device_detected_family[device_id] = family
	if prev != int(family):
		device_prompt_family_changed.emit(device_id, int(family))


func _set_player_detected_family(player_id: int, family: PromptFamily) -> void:
	_player_detected_family[player_id] = family
	if player_id == 0:
		_active_prompt_family = family
	_emit_changed_player_families()


func _emit_changed_player_families() -> void:
	var checked_pids: Array[int] = [0, 1, 2, 3]
	for p: CoopSession.PlayerProfile in CoopSession.get_local_players():
		if not (p.player_id in checked_pids):
			checked_pids.append(p.player_id)
	for pid: int in checked_pids:
		var eff: PromptFamily = get_player_prompt_family(pid)
		var prev: int = int(_last_emitted_player_family.get(pid, -1))
		if prev != int(eff):
			_last_emitted_player_family[pid] = eff
			player_prompt_family_changed.emit(pid, int(eff))
			if pid == 0:
				prompt_family_changed.emit(int(eff))


func get_device_prompt_family(device_id: int) -> PromptFamily:
	if device_id == DEVICE_KEYBOARD:
		return PromptFamily.KEYBOARD
	var owner_pid: int = get_player_for_device(device_id)
	if owner_pid >= 0:
		var override_val: int = SettingsManager.get_player_glyph_override(owner_pid)
		if override_val >= 0:
			return override_val as PromptFamily
	if _device_detected_family.has(device_id):
		return int(_device_detected_family[device_id]) as PromptFamily
	if device_id >= 0:
		return _detect_joypad_family(device_id)
	return PromptFamily.KEYBOARD


func get_player_prompt_family(player_id: int) -> PromptFamily:
	var override_val: int = SettingsManager.get_player_glyph_override(player_id)
	if override_val >= 0:
		return override_val as PromptFamily
	if _player_detected_family.has(player_id):
		return int(_player_detected_family[player_id]) as PromptFamily
	var dev: int = get_player_device(player_id)
	if dev >= 0:
		return _detect_joypad_family(dev)
	if dev == DEVICE_KEYBOARD:
		return PromptFamily.KEYBOARD
	return _active_prompt_family if player_id == 0 else PromptFamily.PLAYSTATION


static func prompt_family_to_name(family: PromptFamily) -> String:
	match family:
		PromptFamily.PLAYSTATION:
			return "PlayStation"
		PromptFamily.XBOX:
			return "Xbox"
		PromptFamily.STEAM:
			return "Steam"
		_:
			return "Keyboard"


func get_player_prompt_family_name(player_id: int) -> String:
	return prompt_family_to_name(get_player_prompt_family(player_id))


func get_prompt_family() -> PromptFamily:
	return get_player_prompt_family(0)


func get_prompt_family_name() -> String:
	return prompt_family_to_name(get_prompt_family())


func set_player_prompt_family_override(player_id: int, family: PromptFamily) -> void:
	SettingsManager.set_player_glyph_override(player_id, int(family))


func clear_player_prompt_family_override(player_id: int) -> void:
	SettingsManager.set_player_glyph_override(player_id, -1)


func set_prompt_family_override(family: PromptFamily) -> void:
	set_player_prompt_family_override(0, family)


func clear_prompt_family_override() -> void:
	clear_player_prompt_family_override(0)


# ------------------------------------------------------------------
# Input Context Separation (GAMEPLAY / PERSONAL_UI / GLOBAL_UI)
# ------------------------------------------------------------------

func set_global_ui_active(active: bool) -> void:
	if _global_ui_active == active:
		return
	_global_ui_active = active
	_latch_all_devices()
	for pid_val: Variant in _prev_buttons.keys():
		_clear_live_button_edges(int(pid_val))


func is_global_ui_active() -> bool:
	return _global_ui_active


func set_ui_blocking_gameplay(blocked: bool) -> void:
	set_global_ui_active(blocked)


func is_gameplay_input_blocked() -> bool:
	return _global_ui_active


func set_player_personal_ui_active(player_id: int, active: bool) -> void:
	var was_active: bool = _personal_ui_players.has(player_id)
	if was_active == active:
		return
	if active:
		_personal_ui_players[player_id] = true
	else:
		_personal_ui_players.erase(player_id)
	var dev: int = get_player_device(player_id)
	if dev >= 0:
		_latch_device_inputs(dev)
		_ui_nav_dir.erase(dev)
		_ui_nav_timer.erase(dev)
	if player_id == 0:
		_latch_keyboard_inputs()
	_clear_live_button_edges(player_id)


func is_player_personal_ui_active(player_id: int) -> bool:
	return _personal_ui_players.has(player_id)


func set_device_personal_ui_active(device_id: int, active: bool) -> void:
	var was_active: bool = _personal_ui_devices.has(device_id)
	if was_active == active:
		return
	if active:
		_personal_ui_devices[device_id] = true
	else:
		_personal_ui_devices.erase(device_id)
	_latch_device_inputs(device_id)
	_ui_nav_dir.erase(device_id)
	_ui_nav_timer.erase(device_id)


func is_device_personal_ui_active(device_id: int) -> bool:
	return _personal_ui_devices.has(device_id)


func clear_all_personal_ui_states() -> void:
	_personal_ui_players.clear()
	_personal_ui_devices.clear()
	_ui_nav_dir.clear()
	_ui_nav_timer.clear()
	_latch_all_devices()


func get_device_context(device_id: int) -> InputContext:
	if _global_ui_active:
		return InputContext.GLOBAL_UI
	if _personal_ui_devices.has(device_id):
		return InputContext.PERSONAL_UI
	if device_id == DEVICE_KEYBOARD:
		if _personal_ui_players.has(0):
			return InputContext.PERSONAL_UI
		return InputContext.GAMEPLAY
	var pid: int = get_player_for_device(device_id)
	if pid >= 0 and _personal_ui_players.has(pid):
		return InputContext.PERSONAL_UI
	return InputContext.GAMEPLAY


func get_player_context(player_id: int) -> InputContext:
	if _global_ui_active:
		return InputContext.GLOBAL_UI
	if _personal_ui_players.has(player_id):
		return InputContext.PERSONAL_UI
	return InputContext.GAMEPLAY


func _latch_all_devices() -> void:
	_latch_keyboard_inputs()
	for dev_val: Variant in _known_joypads.keys():
		_latch_device_inputs(int(dev_val))
	for cid: int in Input.get_connected_joypads():
		_latch_device_inputs(cid)


func _latch_device_inputs(dev: int) -> void:
	if dev < 0:
		return
	_device_button_queued_press.erase(dev)
	var btn_latch: Dictionary = {}
	for btn_idx: int in range(25):
		if _get_raw_device_button(dev, btn_idx):
			btn_latch[btn_idx] = true
	_latched_buttons[dev] = btn_latch

	var axis_latch: Dictionary = {}
	for trig_axis: int in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
		if _get_raw_device_axis(dev, trig_axis) >= TRIGGER_THRESHOLD:
			axis_latch[trig_axis] = true
	_latched_axes[dev] = axis_latch


func _latch_keyboard_inputs() -> void:
	var keys_to_check: Array[Key] = [
		KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE, KEY_TAB,
		KEY_W, KEY_A, KEY_S, KEY_D, KEY_J, KEY_Z, KEY_L, KEY_Q, KEY_E,
		KEY_F, KEY_R, KEY_G, KEY_I, KEY_B, KEY_C, KEY_K, KEY_V, KEY_M,
		KEY_T, KEY_X, KEY_MINUS, KEY_EQUAL, KEY_BRACKETLEFT, KEY_BRACKETRIGHT,
		KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT,
	]
	for k: Key in keys_to_check:
		if Input.is_key_pressed(k):
			_latched_keys[int(k)] = true


func _is_button_latched(dev: int, btn: int) -> bool:
	if not _latched_buttons.has(dev):
		return false
	var latch_map: Dictionary = _latched_buttons[dev] as Dictionary
	return bool(latch_map.get(btn, false))


func _is_trigger_latched(dev: int, axis: int) -> bool:
	if not _latched_axes.has(dev):
		return false
	var latch_map: Dictionary = _latched_axes[dev] as Dictionary
	return bool(latch_map.get(axis, false))


func _is_key_held_unlatched(code: Key) -> bool:
	var raw: bool = Input.is_key_pressed(code)
	if not raw:
		_latched_keys.erase(int(code))
		return false
	if bool(_latched_keys.get(int(code), false)):
		return false
	return true


# ------------------------------------------------------------------
# Raw per-device button & axis tracking
# ------------------------------------------------------------------

func _get_raw_device_button(dev: int, btn: int) -> bool:
	if dev < 0:
		return false
	if _device_buttons.has(dev):
		var bmap: Dictionary = _device_buttons[dev] as Dictionary
		if bmap.has(btn):
			return bool(bmap[btn])
	if Input.get_connected_joypads().has(dev):
		return Input.is_joy_button_pressed(dev, btn as JoyButton)
	return false


func _get_device_button(dev: int, btn: int) -> bool:
	if _device_button_queued_press.has(dev):
		var qmap: Dictionary = _device_button_queued_press[dev] as Dictionary
		if bool(qmap.get(btn, false)) and not _is_button_latched(dev, btn):
			return true
	var raw: bool = _get_raw_device_button(dev, btn)
	if not raw:
		if _latched_buttons.has(dev):
			(_latched_buttons[dev] as Dictionary).erase(btn)
		return false
	if _is_button_latched(dev, btn):
		return false
	return true


func _get_raw_device_axis(dev: int, axis: int) -> float:
	if dev < 0:
		return 0.0
	if _device_axes.has(dev):
		var amap: Dictionary = _device_axes[dev] as Dictionary
		if amap.has(axis):
			return float(amap[axis])
	if Input.get_connected_joypads().has(dev):
		return Input.get_joy_axis(dev, axis as JoyAxis)
	return 0.0


func _get_device_trigger_pressed(dev: int, axis: int) -> bool:
	var val: float = _get_raw_device_axis(dev, axis)
	if val < TRIGGER_THRESHOLD * 0.5:
		if _latched_axes.has(dev):
			(_latched_axes[dev] as Dictionary).erase(axis)
		return false
	if _is_trigger_latched(dev, axis):
		return false
	return val >= TRIGGER_THRESHOLD


func _record_device_button(dev: int, btn: int, pressed: bool) -> void:
	_known_joypads[dev] = true
	if not _device_buttons.has(dev):
		_device_buttons[dev] = {}
	(_device_buttons[dev] as Dictionary)[btn] = pressed
	if not pressed and _latched_buttons.has(dev):
		(_latched_buttons[dev] as Dictionary).erase(btn)


func _record_device_axis(dev: int, axis: int, axis_value: float) -> void:
	_known_joypads[dev] = true
	if not _device_axes.has(dev):
		_device_axes[dev] = {}
	(_device_axes[dev] as Dictionary)[axis] = axis_value
	if (axis == JOY_AXIS_TRIGGER_LEFT or axis == JOY_AXIS_TRIGGER_RIGHT) and axis_value < TRIGGER_THRESHOLD * 0.5:
		if _latched_axes.has(dev):
			(_latched_axes[dev] as Dictionary).erase(axis)


# ------------------------------------------------------------------
# Input event router (runs BEFORE Viewport GUI and all _unhandled_input)
# ------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if event is InputEventAction:
		var act_ev: InputEventAction = event as InputEventAction
		var act_name: String = String(act_ev.action)
		_synthetic_actions[act_name] = act_ev.pressed
		if act_ev.pressed and not _global_ui_active and not _personal_ui_players.has(0):
			_synthetic_actions_queued[act_name] = true
		return

	if event is InputEventKey:
		var key_ev: InputEventKey = event as InputEventKey
		var key_code: Key = key_ev.physical_keycode if key_ev.physical_keycode != KEY_NONE else key_ev.keycode
		if key_ev.keycode == KEY_SHIFT and key_ev.location == KEY_LOCATION_RIGHT:
			_right_shift_held = key_ev.pressed
		if not key_ev.pressed:
			_latched_keys.erase(int(key_code))
			_latched_keys.erase(int(key_ev.keycode))
			return
		if not key_ev.echo:
			if get_player_device(0) == DEVICE_KEYBOARD or CoopSession.get_local_players().size() <= 1:
				_set_player_detected_family(0, PromptFamily.KEYBOARD)
			if not _global_ui_active and _personal_ui_players.has(0):
				if _handle_keyboard_personal_ui(key_ev):
					_consume_input()
		return

	if event is InputEventMouseButton:
		var mb_ev: InputEventMouseButton = event as InputEventMouseButton
		if mb_ev.pressed:
			if get_player_device(0) == DEVICE_KEYBOARD or CoopSession.get_local_players().size() <= 1:
				_set_player_detected_family(0, PromptFamily.KEYBOARD)
		return

	if event is InputEventJoypadButton:
		var jb_ev: InputEventJoypadButton = event as InputEventJoypadButton
		var dev: int = jb_ev.device
		var btn: int = int(jb_ev.button_index)
		_record_device_button(dev, btn, jb_ev.pressed)

		var fam: PromptFamily = _detect_joypad_family(dev)
		_set_device_detected_family(dev, fam)
		var owner_pid: int = get_player_for_device(dev)

		if jb_ev.pressed:
			# Auto-claim joypad for P0 if P0 has no joypad yet, unless Options pressed in Gameplay
			# (Options on an unassigned controller in Main Zone opens Couch Join!)
			if owner_pid < 0 and not _personal_ui_devices.has(dev):
				var p0_dev: int = get_player_device(0)
				var p0_can_claim: bool = (p0_dev == DEVICE_KEYBOARD or p0_dev == DEVICE_NONE) and CoopSession.get_player(0) != null
				if p0_can_claim and (_global_ui_active or (dev == 0 and btn != JOY_BUTTON_START)):
					assign_device_to_player(0, dev)
					owner_pid = 0

			if owner_pid >= 0:
				_set_player_detected_family(owner_pid, fam)

		var ctx: InputContext = get_device_context(dev)
		match ctx:
			InputContext.GLOBAL_UI:
				if jb_ev.pressed and _is_button_latched(dev, btn):
					_consume_input()
				return
			InputContext.PERSONAL_UI:
				_consume_input()
				if jb_ev.pressed and not _is_button_latched(dev, btn):
					_route_joypad_personal_ui_button(dev, btn)
				elif not jb_ev.pressed:
					_clear_ui_nav_if_released(dev, btn)
				return
			InputContext.GAMEPLAY:
				_consume_input()
				if jb_ev.pressed and not _is_button_latched(dev, btn):
					if not _device_button_queued_press.has(dev):
						_device_button_queued_press[dev] = {}
					(_device_button_queued_press[dev] as Dictionary)[btn] = true
				if jb_ev.pressed and owner_pid < 0 and btn == JOY_BUTTON_START and not _is_button_latched(dev, btn):
					var sel_held: bool = _get_raw_device_button(dev, JOY_BUTTON_BACK) or _get_raw_device_button(dev, JOY_BUTTON_TOUCHPAD_INDEX)
					if not sel_held:
						unassigned_join_requested.emit(dev)
				return

	if event is InputEventJoypadMotion:
		var jm_ev: InputEventJoypadMotion = event as InputEventJoypadMotion
		var dev: int = jm_ev.device
		var axis: int = int(jm_ev.axis)
		_record_device_axis(dev, axis, jm_ev.axis_value)

		if absf(jm_ev.axis_value) > 0.35:
			var fam: PromptFamily = _detect_joypad_family(dev)
			_set_device_detected_family(dev, fam)
			var owner_pid: int = get_player_for_device(dev)
			if owner_pid < 0 and not _personal_ui_devices.has(dev):
				var p0_dev: int = get_player_device(0)
				var p0_can_claim: bool = (p0_dev == DEVICE_KEYBOARD or p0_dev == DEVICE_NONE) and CoopSession.get_player(0) != null
				if p0_can_claim and (_global_ui_active or dev == 0) and absf(jm_ev.axis_value) > 0.5:
					assign_device_to_player(0, dev)
					owner_pid = 0
			if owner_pid >= 0:
				_set_player_detected_family(owner_pid, fam)

		var ctx: InputContext = get_device_context(dev)
		if ctx == InputContext.GAMEPLAY or ctx == InputContext.PERSONAL_UI:
			_consume_input()


func _consume_input() -> void:
	var vp: Viewport = get_viewport()
	if vp != null:
		vp.set_input_as_handled()


func _handle_keyboard_personal_ui(key_ev: InputEventKey) -> bool:
	var vp: Viewport = get_viewport()
	var focus_owner: Control = vp.gui_get_focus_owner() if vp != null else null
	var typing_in_line_edit: bool = focus_owner is LineEdit

	var action: String = ""
	match key_ev.keycode:
		KEY_ESCAPE:
			action = "ui_cancel"
		KEY_ENTER, KEY_KP_ENTER:
			action = "ui_accept"
		KEY_UP:
			if not typing_in_line_edit:
				action = "ui_up"
		KEY_DOWN:
			if not typing_in_line_edit:
				action = "ui_down"
		KEY_LEFT:
			if not typing_in_line_edit:
				action = "ui_left"
		KEY_RIGHT:
			if not typing_in_line_edit:
				action = "ui_right"
		KEY_BRACKETLEFT:
			if not typing_in_line_edit:
				action = "ui_tab_prev"
		KEY_BRACKETRIGHT:
			if not typing_in_line_edit:
				action = "ui_tab_next"
		KEY_G:
			if not typing_in_line_edit:
				action = "ui_secondary"
		KEY_X:
			if not typing_in_line_edit:
				action = "ui_tertiary"
	if action.is_empty():
		return false
	personal_ui_action.emit(0, false, action)
	return true


func _route_joypad_personal_ui_button(dev: int, btn: int) -> void:
	var is_dev_owner: bool = _personal_ui_devices.has(dev)
	var owner_id: int = dev if is_dev_owner else get_player_for_device(dev)
	if owner_id < 0:
		return
	var action: String = ""
	match btn:
		JOY_BUTTON_A:
			action = "ui_accept"
		JOY_BUTTON_B:
			action = "ui_cancel"
		JOY_BUTTON_X:
			action = "ui_secondary"
		JOY_BUTTON_Y:
			action = "ui_tertiary"
		JOY_BUTTON_LEFT_SHOULDER:
			action = "ui_tab_prev"
		JOY_BUTTON_RIGHT_SHOULDER:
			action = "ui_tab_next"
		JOY_BUTTON_DPAD_UP:
			action = "ui_up"
		JOY_BUTTON_DPAD_DOWN:
			action = "ui_down"
		JOY_BUTTON_DPAD_LEFT:
			action = "ui_left"
		JOY_BUTTON_DPAD_RIGHT:
			action = "ui_right"
	if action.is_empty():
		return
	if action in ["ui_up", "ui_down", "ui_left", "ui_right"]:
		_ui_nav_dir[dev] = action
		_ui_nav_timer[dev] = UI_REPEAT_INITIAL
	personal_ui_action.emit(owner_id, is_dev_owner, action)


func _clear_ui_nav_if_released(dev: int, btn: int) -> void:
	var cur_dir: String = str(_ui_nav_dir.get(dev, ""))
	if (
		(btn == JOY_BUTTON_DPAD_UP and cur_dir == "ui_up")
		or (btn == JOY_BUTTON_DPAD_DOWN and cur_dir == "ui_down")
		or (btn == JOY_BUTTON_DPAD_LEFT and cur_dir == "ui_left")
		or (btn == JOY_BUTTON_DPAD_RIGHT and cur_dir == "ui_right")
	):
		_ui_nav_dir[dev] = ""
		_ui_nav_timer[dev] = 0.0


# ------------------------------------------------------------------
# Physics frame polling
# ------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_poll_global_shortcuts()
	_process_personal_ui_navigation(delta)
	for profile: CoopSession.PlayerProfile in CoopSession.get_local_players():
		var pid: int = profile.player_id
		if not _current_frames.has(pid):
			_init_player_state(pid)
		if get_player_context(pid) != InputContext.GAMEPLAY:
			_clear_live_button_edges(pid)
			var neutral: PlayerInputFrame = PlayerInputFrame.new()
			neutral.player_id = pid
			_current_frames[pid] = neutral
			_heavy_just_pressed[pid] = false
		else:
			_current_frames[pid] = _poll_local_player(pid, profile.local_slot, delta)
	_device_button_queued_press.clear()
	_synthetic_actions_queued.clear()


func _process_personal_ui_navigation(delta: float) -> void:
	if _global_ui_active:
		return
	var ui_devices: Array[int] = []
	for d_val: Variant in _personal_ui_devices.keys():
		var dev: int = int(d_val)
		if dev >= 0 and not (dev in ui_devices):
			ui_devices.append(dev)
	for p_val: Variant in _personal_ui_players.keys():
		var dev: int = get_player_device(int(p_val))
		if dev >= 0 and not (dev in ui_devices):
			ui_devices.append(dev)

	for dev: int in ui_devices:
		var is_dev_owner: bool = _personal_ui_devices.has(dev)
		var owner_id: int = dev if is_dev_owner else get_player_for_device(dev)
		if owner_id < 0:
			continue

		var desired_dir: String = ""
		if _get_device_button(dev, JOY_BUTTON_DPAD_UP):
			desired_dir = "ui_up"
		elif _get_device_button(dev, JOY_BUTTON_DPAD_DOWN):
			desired_dir = "ui_down"
		elif _get_device_button(dev, JOY_BUTTON_DPAD_LEFT):
			desired_dir = "ui_left"
		elif _get_device_button(dev, JOY_BUTTON_DPAD_RIGHT):
			desired_dir = "ui_right"
		else:
			var lx: float = _get_raw_device_axis(dev, JOY_AXIS_LEFT_X)
			var ly: float = _get_raw_device_axis(dev, JOY_AXIS_LEFT_Y)
			if absf(ly) >= absf(lx) and absf(ly) >= STICK_UI_THRESHOLD:
				desired_dir = "ui_up" if ly < 0.0 else "ui_down"
			elif absf(lx) >= STICK_UI_THRESHOLD:
				desired_dir = "ui_left" if lx < 0.0 else "ui_right"

		var prev_dir: String = str(_ui_nav_dir.get(dev, ""))
		if desired_dir.is_empty():
			_ui_nav_dir[dev] = ""
			_ui_nav_timer[dev] = 0.0
		elif desired_dir != prev_dir:
			_ui_nav_dir[dev] = desired_dir
			_ui_nav_timer[dev] = UI_REPEAT_INITIAL
			personal_ui_action.emit(owner_id, is_dev_owner, desired_dir)
		else:
			var t: float = float(_ui_nav_timer.get(dev, UI_REPEAT_INITIAL)) - delta
			if t <= 0.0:
				_ui_nav_timer[dev] = UI_REPEAT_INTERVAL
				personal_ui_action.emit(owner_id, is_dev_owner, desired_dir)
			else:
				_ui_nav_timer[dev] = t


func _clear_live_button_edges(player_id: int) -> void:
	_prev_buttons[player_id] = {}
	_dodge_hold_times[player_id] = 0.0
	_dodge_sprint_triggered[player_id] = false
	_ab1_pending_timer[player_id] = 0.0
	_ab2_pending_timer[player_id] = 0.0


func _get_all_active_joypads() -> Array[int]:
	var result: Array[int] = []
	for cid: int in Input.get_connected_joypads():
		if not (cid in result):
			result.append(cid)
	for k: Variant in _known_joypads.keys():
		var dev: int = int(k)
		if dev >= 0 and not (dev in result):
			result.append(dev)
	return result


func _poll_global_shortcuts() -> void:
	var joypads: Array[int] = _get_all_active_joypads()

	# 1. Debug menu: Create/Back/Touchpad + Options/Start held together OR F12 (debug_menu)
	var debug_combo: bool = _is_inputmap_key_held("debug_menu") or bool(_synthetic_actions.get("debug_menu", false))
	if not debug_combo:
		for joy_id: int in joypads:
			var select_held: bool = _get_raw_device_button(joy_id, JOY_BUTTON_BACK) or _get_raw_device_button(joy_id, JOY_BUTTON_TOUCHPAD_INDEX)
			var start_held: bool = _get_raw_device_button(joy_id, JOY_BUTTON_START)
			if select_held and start_held:
				debug_combo = true
				break
	if debug_combo and not _prev_debug_combo_held:
		debug_menu_requested.emit()
	_prev_debug_combo_held = debug_combo

	# 2. Fast-forward Day/Night: T (fast_forward_time) or L3 + R3 (only in GAMEPLAY)
	var stick_combo_held: bool = false
	for joy_id: int in joypads:
		if get_device_context(joy_id) == InputContext.GAMEPLAY:
			if _get_device_button(joy_id, JOY_BUTTON_LEFT_STICK) and _get_device_button(joy_id, JOY_BUTTON_RIGHT_STICK):
				stick_combo_held = true
				break
	var t_held: bool = false
	if not _global_ui_active and not _personal_ui_players.has(0):
		t_held = _is_inputmap_key_held("fast_forward_time") or bool(_synthetic_actions.get("fast_forward_time", false))
	var ff_combo_now: bool = t_held or stick_combo_held
	if ff_combo_now and not _prev_ff_combo_held:
		WorldState.toggle_fast_forward()
	_prev_ff_combo_held = ff_combo_now

	# 3. Solo Zoom In / Zoom Out (only in GAMEPLAY when solo and not holding L3+R3 together)
	var is_solo: bool = CoopSession.get_local_players().size() <= 1
	if not _global_ui_active and not _personal_ui_players.has(0) and is_solo and not stick_combo_held:
		var p0_dev: int = get_player_device(0)
		var zin_held: bool = _is_inputmap_key_held("zoom_in") or bool(_synthetic_actions.get("zoom_in", false))
		var zout_held: bool = _is_inputmap_key_held("zoom_out") or bool(_synthetic_actions.get("zoom_out", false))
		if p0_dev >= 0:
			if _get_device_button(p0_dev, JOY_BUTTON_RIGHT_STICK):
				zin_held = true
			if _get_device_button(p0_dev, JOY_BUTTON_LEFT_STICK):
				zout_held = true
		if zin_held and not _prev_zoom_in_held and not zout_held:
			zoom_step_requested.emit(-2.0)
		elif zout_held and not _prev_zoom_out_held and not zin_held:
			zoom_step_requested.emit(2.0)
		_prev_zoom_in_held = zin_held
		_prev_zoom_out_held = zout_held
	else:
		_prev_zoom_in_held = false
		_prev_zoom_out_held = false


func _poll_local_player(player_id: int, local_slot: int, delta: float) -> PlayerInputFrame:
	var frame: PlayerInputFrame = PlayerInputFrame.new()
	frame.player_id = player_id
	var next_seq: int = int(_seq_counters.get(player_id, 0)) + 1
	_seq_counters[player_id] = next_seq
	frame.seq = next_seq

	var joy_id: int = get_player_device(player_id)
	var deadzone: float = SettingsManager.stick_deadzone
	var allow_p1_keyboard: bool = (local_slot == 0)
	var allow_p2_keyboard: bool = (local_slot == 1 and joy_id < 0)

	var move_vec: Vector2 = Vector2.ZERO
	var aim_vec: Vector2 = Vector2.ZERO

	if joy_id >= 0:
		var lx: float = _get_raw_device_axis(joy_id, JOY_AXIS_LEFT_X)
		var ly: float = _get_raw_device_axis(joy_id, JOY_AXIS_LEFT_Y)
		var raw_move: Vector2 = Vector2(lx, ly)
		if raw_move.length() > deadzone:
			var scaled: float = (raw_move.length() - deadzone) / maxf(0.001, 1.0 - deadzone)
			scaled = clampf(scaled * SettingsManager.move_sensitivity, 0.0, 1.0)
			move_vec += raw_move.normalized() * scaled

		var rx: float = _get_raw_device_axis(joy_id, JOY_AXIS_RIGHT_X)
		var ry: float = _get_raw_device_axis(joy_id, JOY_AXIS_RIGHT_Y)
		if SettingsManager.invert_x:
			rx = -rx
		if SettingsManager.invert_y:
			ry = -ry
		var raw_aim: Vector2 = Vector2(rx, ry)
		if raw_aim.length() > deadzone:
			aim_vec = raw_aim.normalized()

	if allow_p1_keyboard:
		var kb_move: Vector2 = _read_keyboard_move_vector()
		if kb_move.length_squared() > 0.0:
			move_vec = (move_vec + kb_move.normalized()).limit_length(1.0)
	elif allow_p2_keyboard:
		var p2_move: Vector2 = Vector2.ZERO
		if _is_key_held_unlatched(KEY_LEFT):
			p2_move.x -= 1.0
		if _is_key_held_unlatched(KEY_RIGHT):
			p2_move.x += 1.0
		if _is_key_held_unlatched(KEY_UP):
			p2_move.y -= 1.0
		if _is_key_held_unlatched(KEY_DOWN):
			p2_move.y += 1.0
		if p2_move.length_squared() > 0.0:
			move_vec = (move_vec + p2_move.normalized()).limit_length(1.0)

	frame.move_axis = move_vec
	if aim_vec.length_squared() > 0.0:
		frame.aim_axis = aim_vec
	elif move_vec.length_squared() > 0.0:
		frame.aim_axis = move_vec.normalized()

	# Per-device action polling (NO global device -1 reads!)
	var attack_held: bool = _is_player_action_held(joy_id, allow_p1_keyboard, allow_p2_keyboard, "attack")
	var heavy_held: bool = _is_player_action_held(joy_id, allow_p1_keyboard, allow_p2_keyboard, "heavy_attack")
	var dodge_held: bool = _is_player_action_held(joy_id, allow_p1_keyboard, allow_p2_keyboard, "dodge")
	var block_held: bool = _is_player_action_held(joy_id, allow_p1_keyboard, allow_p2_keyboard, "block")
	var ab1_held: bool = _is_player_action_held(joy_id, allow_p1_keyboard, allow_p2_keyboard, "ability_1")
	var ab2_held: bool = _is_player_action_held(joy_id, allow_p1_keyboard, allow_p2_keyboard, "ability_2")
	var interact_held: bool = _is_player_action_held(joy_id, allow_p1_keyboard, allow_p2_keyboard, "interact")
	var potion_held: bool = _is_player_action_held(joy_id, allow_p1_keyboard, allow_p2_keyboard, "potion")
	var switch_held: bool = _is_player_action_held(joy_id, allow_p1_keyboard, allow_p2_keyboard, "weapon_switch")
	var pause_held: bool = _is_player_action_held(joy_id, allow_p1_keyboard, allow_p2_keyboard, "pause")
	var map_held: bool = _is_player_action_held(joy_id, allow_p1_keyboard, allow_p2_keyboard, "map")
	var open_inv_held: bool = _is_player_action_held(joy_id, allow_p1_keyboard, allow_p2_keyboard, "open_inventory")
	var open_char_held: bool = _is_player_action_held(joy_id, allow_p1_keyboard, allow_p2_keyboard, "open_character")
	var open_ab_held: bool = _is_player_action_held(joy_id, allow_p1_keyboard, allow_p2_keyboard, "open_abilities")
	var drop_held: bool = _is_player_action_held(joy_id, allow_p1_keyboard, allow_p2_keyboard, "drop_item")

	# Controller combo: L1 (block) + D-Pad Down -> Quick Drop Item (suppresses Open Inventory!)
	if joy_id >= 0 and _get_device_button(joy_id, JOY_BUTTON_LEFT_SHOULDER) and _get_device_button(joy_id, JOY_BUTTON_DPAD_DOWN):
		drop_held = true
		open_inv_held = false

	# Suppress pause/map when Create/Touchpad + Options debug combo is held on this controller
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
	var prev_open_inv: bool = bool(prev.get("open_inventory", false))
	var prev_open_char: bool = bool(prev.get("open_character", false))
	var prev_open_ab: bool = bool(prev.get("open_abilities", false))

	frame.attack_pressed = attack_held
	frame.attack_just_pressed = attack_held and not prev_attack
	frame.heavy_attack_just_pressed = heavy_held and not prev_heavy
	_heavy_just_pressed[player_id] = frame.heavy_attack_just_pressed
	frame.dodge_held = dodge_held
	frame.block_held = block_held
	frame.block_just_pressed = block_held and not prev_block
	frame.interact_held = interact_held
	frame.interact_just_pressed = interact_held and not prev_interact
	frame.potion_just_pressed = potion_held and not prev_potion
	frame.drop_item_just_pressed = drop_held and not prev_drop
	frame.weapon_switch_just_pressed = switch_held and not prev_switch
	frame.pause_just_pressed = pause_held and not prev_pause

	if frame.pause_just_pressed and not _prev_debug_combo_held:
		pause_requested.emit(player_id)
	if map_held and not prev_map and not _prev_debug_combo_held:
		map_requested.emit(player_id)
	if open_inv_held and not prev_open_inv:
		open_inventory_requested.emit(player_id)
	if open_char_held and not prev_open_char:
		open_character_requested.emit(player_id)
	if open_ab_held and not prev_open_ab:
		open_abilities_requested.emit(player_id)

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
		"open_inventory": open_inv_held,
		"open_character": open_char_held,
		"open_abilities": open_ab_held,
	}

	return frame


func _read_keyboard_move_vector() -> Vector2:
	var v: Vector2 = Vector2.ZERO
	if _is_inputmap_key_held("move_left") or bool(_synthetic_actions.get("move_left", false)):
		v.x -= 1.0
	if _is_inputmap_key_held("move_right") or bool(_synthetic_actions.get("move_right", false)):
		v.x += 1.0
	if _is_inputmap_key_held("move_up") or bool(_synthetic_actions.get("move_up", false)):
		v.y -= 1.0
	if _is_inputmap_key_held("move_down") or bool(_synthetic_actions.get("move_down", false)):
		v.y += 1.0
	return v


func _is_inputmap_key_held(action_name: String) -> bool:
	if not InputMap.has_action(action_name):
		return false
	for ev: InputEvent in InputMap.action_get_events(action_name):
		if ev is InputEventKey:
			var kev: InputEventKey = ev as InputEventKey
			var code: Key = kev.physical_keycode if kev.physical_keycode != KEY_NONE else kev.keycode
			if code != KEY_NONE and _is_key_held_unlatched(code):
				return true
	return false


func _is_device_action_pressed(joy_id: int, action_name: String) -> bool:
	if joy_id < 0 or not InputMap.has_action(action_name):
		return false
	for ev: InputEvent in InputMap.action_get_events(action_name):
		if ev is InputEventJoypadButton:
			var jb: InputEventJoypadButton = ev as InputEventJoypadButton
			if _get_device_button(joy_id, int(jb.button_index)):
				return true
		elif ev is InputEventJoypadMotion:
			var jm: InputEventJoypadMotion = ev as InputEventJoypadMotion
			if jm.axis == JOY_AXIS_TRIGGER_LEFT or jm.axis == JOY_AXIS_TRIGGER_RIGHT:
				if _get_device_trigger_pressed(joy_id, int(jm.axis)):
					return true
			else:
				var axis_val: float = _get_raw_device_axis(joy_id, int(jm.axis))
				if jm.axis_value > 0.0 and axis_val > TRIGGER_THRESHOLD:
					return true
				if jm.axis_value < 0.0 and axis_val < -TRIGGER_THRESHOLD:
					return true
	return false


func _is_player_action_held(
	joy_id: int,
	allow_p1_keyboard: bool,
	allow_p2_keyboard: bool,
	action: String
) -> bool:
	# 1. Per-device controller check (strictly isolated to this player's device!)
	if joy_id >= 0 and _is_device_action_pressed(joy_id, action):
		return true

	# 2. P1 keyboard + synthetic InputEventAction
	if allow_p1_keyboard:
		if bool(_synthetic_actions.get(action, false)) or bool(_synthetic_actions_queued.get(action, false)):
			return true
		# Avoid I/K collision only if P2 keyboard fallback is actively used
		if allow_p2_keyboard:
			pass
		elif _is_p2_keyboard_active() and (action == "open_inventory" or action == "open_abilities"):
			if action == "open_inventory":
				return _is_key_held_unlatched(KEY_B)
			if action == "open_abilities":
				return _is_key_held_unlatched(KEY_V)
		if _is_inputmap_key_held(action):
			return true

	# 3. P2 keyboard fallback (only when P2 is local and has no joypad assigned)
	if allow_p2_keyboard:
		match action:
			"attack":
				return _is_key_held_unlatched(KEY_K)
			"heavy_attack":
				return _is_key_held_unlatched(KEY_PERIOD)
			"dodge":
				return _right_shift_held
			"block":
				return _is_key_held_unlatched(KEY_I)
			"ability_1":
				return _is_key_held_unlatched(KEY_U)
			"ability_2":
				return _is_key_held_unlatched(KEY_O)
			"interact":
				return _is_key_held_unlatched(KEY_ENTER) or _is_key_held_unlatched(KEY_KP_ENTER)
			"potion":
				return _is_key_held_unlatched(KEY_P)
			"weapon_switch":
				return _is_key_held_unlatched(KEY_N)
			"drop_item":
				return _is_key_held_unlatched(KEY_SLASH)
	return false


func _is_p2_keyboard_active() -> bool:
	var locals: Array[CoopSession.PlayerProfile] = CoopSession.get_local_players()
	for p: CoopSession.PlayerProfile in locals:
		if p.local_slot == 1 and get_player_device(p.player_id) < 0:
			return true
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


func reset_router_state() -> void:
	_injected_frames.clear()
	_device_buttons.clear()
	_device_button_queued_press.clear()
	_device_axes.clear()
	_latched_buttons.clear()
	_latched_axes.clear()
	_latched_keys.clear()
	_synthetic_actions.clear()
	_synthetic_actions_queued.clear()
	_global_ui_active = false
	_personal_ui_players.clear()
	_personal_ui_devices.clear()
	_ui_nav_dir.clear()
	_ui_nav_timer.clear()
	_player_devices.clear()
	_known_joypads.clear()
	_device_family_hints.clear()
	_device_detected_family.clear()
	_player_detected_family.clear()
	_last_emitted_player_family.clear()
	for pid: int in range(4):
		_init_player_state(pid)
	sync_player_devices_with_session()
	_refresh_initial_prompt_family()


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
