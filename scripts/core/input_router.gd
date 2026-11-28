extends Node
## Controller-first input router with automatic PlayStation/Xbox/Steam joypad
## mapping (slots 0..3), full P1 & P2 keyboard fallbacks, Tap-Dodge / Hold-Sprint
## (Hold or Toggle SprintMode), 120ms Ability Synergy window, T / L3+R3 day/night
## fast-forward toggle, and deterministic test injection.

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

# Right-Shift distinction for P2 keyboard fallback
var _right_shift_held: bool = false
var _prev_ff_combo_held: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for pid: int in range(4):
		_init_player_state(pid)


func _init_player_state(player_id: int) -> void:
	_current_frames[player_id] = PlayerInputFrame.new()
	_seq_counters[player_id] = 0
	_prev_buttons[player_id] = {}
	_dodge_hold_times[player_id] = 0.0
	_dodge_sprint_triggered[player_id] = false
	_sprint_toggled[player_id] = false
	_ab1_pending_timer[player_id] = 0.0
	_ab2_pending_timer[player_id] = 0.0


func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key_ev: InputEventKey = event as InputEventKey
		if key_ev.keycode == KEY_SHIFT and key_ev.location == KEY_LOCATION_RIGHT:
			_right_shift_held = key_ev.pressed


func _physics_process(delta: float) -> void:
	_poll_global_shortcuts()
	for profile: CoopSession.PlayerProfile in CoopSession.get_local_players():
		var pid: int = profile.player_id
		if not _current_frames.has(pid):
			_init_player_state(pid)
		_current_frames[pid] = _poll_local_player(pid, profile.local_slot, delta)


func _poll_global_shortcuts() -> void:
	var t_held: bool = Input.is_key_pressed(KEY_T)
	var stick_combo_held: bool = false
	for joy_id: int in Input.get_connected_joypads():
		if Input.is_joy_button_pressed(joy_id, JOY_BUTTON_LEFT_STICK) and Input.is_joy_button_pressed(joy_id, JOY_BUTTON_RIGHT_STICK):
			stick_combo_held = true
			break
	var combo_now: bool = t_held or stick_combo_held
	if combo_now and not _prev_ff_combo_held:
		WorldState.toggle_fast_forward()
	_prev_ff_combo_held = combo_now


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

	var joy_id: int = _get_joypad_for_slot(local_slot)
	var deadzone: float = SettingsManager.stick_deadzone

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

	# Keyboard fallback axes
	var kb_move: Vector2 = Vector2.ZERO
	if local_slot == 0:
		if Input.is_key_pressed(KEY_A):
			kb_move.x -= 1.0
		if Input.is_key_pressed(KEY_D):
			kb_move.x += 1.0
		if Input.is_key_pressed(KEY_W):
			kb_move.y -= 1.0
		if Input.is_key_pressed(KEY_S):
			kb_move.y += 1.0
	elif local_slot == 1:
		if Input.is_key_pressed(KEY_LEFT):
			kb_move.x -= 1.0
		if Input.is_key_pressed(KEY_RIGHT):
			kb_move.x += 1.0
		if Input.is_key_pressed(KEY_UP):
			kb_move.y -= 1.0
		if Input.is_key_pressed(KEY_DOWN):
			kb_move.y += 1.0

	if kb_move.length_squared() > 0.0:
		move_vec = (move_vec + kb_move.normalized()).limit_length(1.0)
	frame.move_axis = move_vec
	if aim_vec.length_squared() > 0.0:
		frame.aim_axis = aim_vec
	elif move_vec.length_squared() > 0.0:
		frame.aim_axis = move_vec.normalized()

	# Raw held button states (controller + keyboard fallback)
	var attack_held: bool = _is_action_held(local_slot, joy_id, "attack")
	var dodge_held: bool = _is_action_held(local_slot, joy_id, "dodge")
	var block_held: bool = _is_action_held(local_slot, joy_id, "block")
	var ab1_held: bool = _is_action_held(local_slot, joy_id, "ability_1")
	var ab2_held: bool = _is_action_held(local_slot, joy_id, "ability_2")
	var interact_held: bool = _is_action_held(local_slot, joy_id, "interact")
	var potion_held: bool = _is_action_held(local_slot, joy_id, "potion")
	var drop_held: bool = _is_action_held(local_slot, joy_id, "drop_item")
	var switch_held: bool = _is_action_held(local_slot, joy_id, "weapon_switch")
	var pause_held: bool = _is_action_held(local_slot, joy_id, "pause")

	var prev: Dictionary = _prev_buttons.get(player_id, {}) as Dictionary
	var prev_attack: bool = bool(prev.get("attack", false))
	var prev_dodge: bool = bool(prev.get("dodge", false))
	var prev_block: bool = bool(prev.get("block", false))
	var prev_ab1: bool = bool(prev.get("ability_1", false))
	var prev_ab2: bool = bool(prev.get("ability_2", false))
	var prev_interact: bool = bool(prev.get("interact", false))
	var prev_potion: bool = bool(prev.get("potion", false))
	var prev_drop: bool = bool(prev.get("drop_item", false))
	var prev_switch: bool = bool(prev.get("weapon_switch", false))
	var prev_pause: bool = bool(prev.get("pause", false))

	frame.attack_pressed = attack_held
	frame.attack_just_pressed = attack_held and not prev_attack
	frame.dodge_held = dodge_held
	frame.block_held = block_held
	frame.block_just_pressed = block_held and not prev_block
	frame.interact_held = interact_held
	frame.interact_just_pressed = interact_held and not prev_interact
	frame.potion_just_pressed = potion_held and not prev_potion
	frame.drop_item_just_pressed = drop_held and not prev_drop
	frame.weapon_switch_just_pressed = switch_held and not prev_switch
	frame.pause_just_pressed = pause_held and not prev_pause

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
		"dodge": dodge_held,
		"block": block_held,
		"ability_1": ab1_held,
		"ability_2": ab2_held,
		"interact": interact_held,
		"potion": potion_held,
		"drop_item": drop_held,
		"weapon_switch": switch_held,
		"pause": pause_held,
	}

	return frame


func _is_action_held(local_slot: int, joy_id: int, action: String) -> bool:
	# 1. Controller inputs (PlayStation / Xbox / Steam Deck)
	if joy_id >= 0:
		match action:
			"attack":
				if Input.is_joy_button_pressed(joy_id, JOY_BUTTON_X) or Input.get_joy_axis(joy_id, JOY_AXIS_TRIGGER_RIGHT) > 0.5:
					return true
			"dodge":
				if Input.is_joy_button_pressed(joy_id, JOY_BUTTON_A):
					return true
			"block":
				if Input.is_joy_button_pressed(joy_id, JOY_BUTTON_LEFT_SHOULDER) or Input.get_joy_axis(joy_id, JOY_AXIS_TRIGGER_LEFT) > 0.5:
					return true
			"ability_1":
				if Input.is_joy_button_pressed(joy_id, JOY_BUTTON_Y):
					return true
			"ability_2":
				if Input.is_joy_button_pressed(joy_id, JOY_BUTTON_B):
					return true
			"interact":
				if Input.is_joy_button_pressed(joy_id, JOY_BUTTON_RIGHT_SHOULDER):
					return true
			"potion":
				if Input.is_joy_button_pressed(joy_id, JOY_BUTTON_DPAD_UP):
					return true
			"drop_item":
				if Input.is_joy_button_pressed(joy_id, JOY_BUTTON_DPAD_DOWN):
					return true
			"weapon_switch":
				if Input.is_joy_button_pressed(joy_id, JOY_BUTTON_DPAD_LEFT) or Input.is_joy_button_pressed(joy_id, JOY_BUTTON_DPAD_RIGHT):
					return true
			"pause":
				if Input.is_joy_button_pressed(joy_id, JOY_BUTTON_START):
					return true

	# 2. Keyboard fallbacks for Local Couch Play P1 & P2
	if local_slot == 0:
		match action:
			"attack":
				return Input.is_key_pressed(KEY_J)
			"dodge":
				return Input.is_key_pressed(KEY_SPACE)
			"block":
				return Input.is_key_pressed(KEY_L)
			"ability_1":
				return Input.is_key_pressed(KEY_Q)
			"ability_2":
				return Input.is_key_pressed(KEY_E)
			"interact":
				return Input.is_key_pressed(KEY_F)
			"potion":
				return Input.is_key_pressed(KEY_R)
			"weapon_switch":
				return Input.is_key_pressed(KEY_TAB)
			"drop_item":
				return Input.is_key_pressed(KEY_G)
			"pause":
				return Input.is_key_pressed(KEY_ESCAPE)
	elif local_slot == 1:
		match action:
			"attack":
				return Input.is_key_pressed(KEY_K)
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
				return Input.is_key_pressed(KEY_M)
			"pause":
				return false
	return false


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
