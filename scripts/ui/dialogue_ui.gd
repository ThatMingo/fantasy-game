class_name DialogueUI
extends CanvasLayer
## Dedicated Full-Screen Dialogue presentation for quest & story NPCs
## (distinct from popup speech bubbles for everyday NPCs), respecting
## SettingsManager subtitle/dialogue options, an in-game Skip Dialogue action,
## and an interactive Group Voting panel for story decisions.

signal dialogue_opened(speaker_name: String)
signal dialogue_line_changed(line_index: int, text: String)
signal dialogue_skipped()
signal dialogue_completed()
signal story_vote_completed(vote_id: String, winning_option: Dictionary)

const COLOR_BACKDROP: Color = Color(0.05, 0.04, 0.03, 0.78)
const COLOR_PANEL_SOLID: Color = Color(0.14, 0.10, 0.08, 0.98)
const COLOR_PANEL_TRANSPARENT: Color = Color(0.14, 0.10, 0.08, 0.72)
const COLOR_PANEL_NONE: Color = Color(0.14, 0.10, 0.08, 0.0)
const COLOR_BORDER: Color = Color(0.84, 0.68, 0.34, 0.90)
const COLOR_CREAM: Color = Color(0.96, 0.91, 0.80)
const COLOR_MUTED: Color = Color(0.78, 0.72, 0.62)
const COLOR_GOLD: Color = Color(0.96, 0.78, 0.32)
const COLOR_WARN: Color = Color(0.96, 0.56, 0.28)
const COLOR_GOOD: Color = Color(0.42, 0.88, 0.48)

const SUBTITLE_FONT_SIZES: Array[int] = [16, 20, 25, 30]
const BASE_CHARS_PER_SEC: float = 42.0
const AUTO_ADVANCE_DELAY_SEC: float = 1.6

var _is_open: bool = false
var _speaker_name: String = ""
var _speaker_role: String = ""
var _lines: Array[String] = []
var _current_line_idx: int = 0
var _revealed_chars: float = 0.0
var _line_fully_revealed: bool = false
var _auto_advance_timer: float = 0.0

var _vote_system: GroupVoteSystem = null
var _vote_active: bool = false
var _quest_context: Dictionary = {}

var _root: Control
var _backdrop: ColorRect
var _dialogue_panel: PanelContainer
var _speaker_label: Label
var _role_label: Label
var _body_label: RichTextLabel
var _progress_label: Label
var _next_btn: Button
var _skip_btn: Button
var _prompt_bar: HBoxContainer

var _vote_panel: PanelContainer
var _vote_prompt_label: Label
var _tie_banner_label: Label
var _player_votes_box: VBoxContainer
var _vote_options_box: VBoxContainer


func _init() -> void:
	layer = 25
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_build_ui()
	_connect_settings()
	_apply_settings()
	visible = _is_open


func _unhandled_input(event: InputEvent) -> void:
	if not _is_open or not visible:
		return
	if event.is_action_pressed("skip_dialogue"):
		skip_dialogue()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel"):
		if not _vote_active:
			close_dialogue()
			dialogue_completed.emit()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_accept") and not _vote_active:
		var focus_owner: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
		if focus_owner != _next_btn and focus_owner != _skip_btn:
			advance_line()
			get_viewport().set_input_as_handled()


func _exit_tree() -> void:
	var sm: Node = _get_autoload("SettingsManager")
	if sm != null and sm.is_connected("settings_changed", _apply_settings):
		sm.disconnect("settings_changed", _apply_settings)


func _get_autoload(node_name: String) -> Node:
	if is_inside_tree():
		return get_tree().root.get_node_or_null(node_name)
	var ml: MainLoop = Engine.get_main_loop()
	if ml is SceneTree:
		return (ml as SceneTree).root.get_node_or_null(node_name)
	return null


func _connect_settings() -> void:
	var sm: Node = _get_autoload("SettingsManager")
	if sm != null and not sm.is_connected("settings_changed", _apply_settings):
		sm.connect("settings_changed", _apply_settings)


func _process(delta: float) -> void:
	if not _is_open or delta <= 0.0:
		return
	_step_dialogue(delta)


func step_for_test(delta: float) -> void:
	_step_dialogue(delta)


func _step_dialogue(delta: float) -> void:
	if _lines.is_empty() or _current_line_idx >= _lines.size():
		return

	var full_text: String = _lines[_current_line_idx]
	var speed: float = _get_dialogue_speed()

	if not _line_fully_revealed:
		if speed <= 0.0:
			_revealed_chars = float(full_text.length())
			_line_fully_revealed = true
			_refresh_text_display()
		else:
			_revealed_chars = minf(float(full_text.length()), _revealed_chars + BASE_CHARS_PER_SEC * speed * delta)
			if int(_revealed_chars) >= full_text.length():
				_line_fully_revealed = true
			_refresh_text_display()
		return

	if _is_auto_advance_enabled() and not _vote_active:
		_auto_advance_timer += delta
		if _auto_advance_timer >= AUTO_ADVANCE_DELAY_SEC:
			_auto_advance_timer = 0.0
			advance_line()


func _get_dialogue_speed() -> float:
	var sm: Node = _get_autoload("SettingsManager")
	if sm != null:
		return float(sm.get("dialogue_speed"))
	return 1.0


func _is_auto_advance_enabled() -> bool:
	var sm: Node = _get_autoload("SettingsManager")
	if sm != null:
		return bool(sm.get("dialogue_auto_advance"))
	return false


func open_dialogue(
	speaker_name: String,
	lines: Array[String],
	speaker_role: String = "",
	quest_context: Dictionary = {},
	vote_system_ref: GroupVoteSystem = null
) -> void:
	_speaker_name = speaker_name
	_speaker_role = speaker_role
	_lines = lines.duplicate()
	if _lines.is_empty():
		_lines.append("...")
	_current_line_idx = 0
	_revealed_chars = 0.0
	_auto_advance_timer = 0.0
	_quest_context = quest_context.duplicate(true)
	_vote_system = vote_system_ref
	_vote_active = false
	_is_open = true
	visible = true

	var speed: float = _get_dialogue_speed()
	if speed <= 0.0:
		_revealed_chars = float(_lines[0].length())
		_line_fully_revealed = true
	else:
		_line_fully_revealed = false

	_apply_settings()
	_refresh_text_display()
	_refresh_vote_panel()
	_grab_dialogue_focus()
	dialogue_opened.emit(_speaker_name)
	dialogue_line_changed.emit(0, _lines[0])


func open_story_vote(
	vote_system_ref: GroupVoteSystem,
	speaker_name: String = "Overlook Shrine",
	intro_line: String = ""
) -> void:
	_vote_system = vote_system_ref
	_speaker_name = speaker_name
	_speaker_role = "Story Choice"
	var state: Dictionary = _vote_system.get_state() if _vote_system != null else {}
	var prompt_line: String = intro_line if not intro_line.is_empty() else str(state.get("prompt", "Choose your path."))
	_lines = [prompt_line]
	_current_line_idx = 0
	_revealed_chars = float(prompt_line.length())
	_line_fully_revealed = true
	_auto_advance_timer = 0.0
	_vote_active = _vote_system != null and bool(state.get("is_active", false))
	_is_open = true
	visible = true

	_apply_settings()
	_refresh_text_display()
	_refresh_vote_panel()
	_grab_dialogue_focus()


func _grab_dialogue_focus() -> void:
	if not is_inside_tree():
		return
	if _vote_active and _vote_panel != null and _vote_panel.visible:
		ControllerUIHelper.grab_first_focus(_vote_panel)
	elif _next_btn != null:
		ControllerUIHelper.apply_focus_visuals(_skip_btn)
		ControllerUIHelper.apply_focus_visuals(_next_btn)
		_next_btn.grab_focus()
		(func() -> void:
			if is_instance_valid(_next_btn) and _next_btn.is_inside_tree() and _next_btn.is_visible_in_tree():
				_next_btn.grab_focus()
		).call_deferred()


func advance_line() -> void:
	if not _is_open:
		return
	if _lines.is_empty():
		close_dialogue()
		return

	if not _line_fully_revealed:
		_revealed_chars = float(_lines[_current_line_idx].length())
		_line_fully_revealed = true
		_refresh_text_display()
		return

	if _current_line_idx + 1 < _lines.size():
		_current_line_idx += 1
		_auto_advance_timer = 0.0
		var speed: float = _get_dialogue_speed()
		if speed <= 0.0:
			_revealed_chars = float(_lines[_current_line_idx].length())
			_line_fully_revealed = true
		else:
			_revealed_chars = 0.0
			_line_fully_revealed = false
		_refresh_text_display()
		dialogue_line_changed.emit(_current_line_idx, _lines[_current_line_idx])
	elif _vote_system != null and bool(_vote_system.is_active):
		_vote_active = true
		_refresh_vote_panel()
	else:
		close_dialogue()
		dialogue_completed.emit()


func skip_dialogue() -> void:
	if not _is_open:
		return
	if _vote_system != null and bool(_vote_system.is_active):
		# Skip past remaining flavor lines directly to the interactive Group Vote!
		_current_line_idx = maxi(0, _lines.size() - 1)
		_revealed_chars = float(_lines[_current_line_idx].length())
		_line_fully_revealed = true
		_vote_active = true
		_refresh_text_display()
		_refresh_vote_panel()
		dialogue_skipped.emit()
		return
	dialogue_skipped.emit()
	close_dialogue()
	dialogue_completed.emit()


func cast_player_vote(player_id: int, choice_id_or_index: Variant) -> Dictionary:
	if _vote_system == null:
		return {"accepted": false}
	var res: Dictionary = _vote_system.cast_vote(player_id, choice_id_or_index)
	_refresh_vote_panel()
	if bool(res.get("resolved", false)):
		_vote_active = false
		_refresh_vote_panel()
		_refresh_text_display()
		_grab_dialogue_focus()
		var win_opt: Dictionary = res.get("winning_option", {}) as Dictionary
		story_vote_completed.emit(_vote_system.vote_id, win_opt)
	return res


func close_dialogue() -> void:
	_is_open = false
	_vote_active = false
	visible = false


func is_open() -> bool:
	return _is_open


func is_vote_panel_visible() -> bool:
	return _vote_active and _vote_panel != null and _vote_panel.visible


func get_displayed_text() -> String:
	if _lines.is_empty() or _current_line_idx >= _lines.size():
		return ""
	var full_text: String = _lines[_current_line_idx]
	var count: int = clampi(int(floor(_revealed_chars)), 0, full_text.length())
	return full_text.substr(0, count)


func get_tie_banner_text() -> String:
	if _tie_banner_label != null and _tie_banner_label.visible:
		return _tie_banner_label.text
	return ""


func _apply_settings() -> void:
	var sm: Node = _get_autoload("SettingsManager")
	var show_subtitles: bool = true
	var show_names: bool = true
	var sub_size_idx: int = 1
	var sub_bg_idx: int = 1
	var text_scale: float = 1.0
	var ui_opacity: float = 0.85

	if sm != null:
		show_subtitles = bool(sm.get("subtitles_enabled"))
		show_names = bool(sm.get("subtitle_speaker_names"))
		sub_size_idx = clampi(int(sm.get("subtitle_size")), 0, 3)
		sub_bg_idx = clampi(int(sm.get("subtitle_background")), 0, 2)
		text_scale = float(sm.get("ui_text_scale"))
		ui_opacity = float(sm.get("ui_opacity"))

	if _dialogue_panel != null:
		_dialogue_panel.visible = show_subtitles or _vote_active
		var bg_col: Color = COLOR_PANEL_TRANSPARENT
		var border_col: Color = COLOR_BORDER
		if sub_bg_idx == 0:
			bg_col = COLOR_PANEL_NONE
			border_col = Color(0.0, 0.0, 0.0, 0.0)
		elif sub_bg_idx == 2:
			bg_col = COLOR_PANEL_SOLID
		else:
			bg_col = Color(COLOR_PANEL_TRANSPARENT.r, COLOR_PANEL_TRANSPARENT.g, COLOR_PANEL_TRANSPARENT.b, clampf(ui_opacity, 0.35, 0.92))
		_dialogue_panel.add_theme_stylebox_override("panel", _make_box(bg_col, border_col, 10, 2 if sub_bg_idx != 0 else 0, 18))

	if _speaker_label != null:
		_speaker_label.visible = show_names and not _speaker_name.is_empty()
		_speaker_label.text = _speaker_name

	if _role_label != null:
		_role_label.visible = show_names and not _speaker_role.is_empty()
		_role_label.text = _speaker_role

	var font_px: int = int(round(float(SUBTITLE_FONT_SIZES[sub_size_idx]) * text_scale))
	if _body_label != null:
		_body_label.add_theme_font_size_override("normal_font_size", font_px)


func _refresh_text_display() -> void:
	if _body_label == null:
		return
	var shown: String = get_displayed_text()
	_body_label.text = shown
	if _progress_label != null:
		_progress_label.text = "Line %d / %d" % [_current_line_idx + 1, maxi(1, _lines.size())]
	if _next_btn != null:
		if not _line_fully_revealed:
			_next_btn.text = "Reveal"
		elif _current_line_idx + 1 < _lines.size():
			_next_btn.text = "Continue"
		elif _vote_system != null and bool(_vote_system.is_active):
			_next_btn.text = "Begin Vote"
		else:
			_next_btn.text = "Finish"


func _refresh_vote_panel() -> void:
	if _vote_panel == null:
		return
	if _vote_system == null or not _vote_active:
		_vote_panel.visible = false
		return

	_vote_panel.visible = true
	var state: Dictionary = _vote_system.get_state()
	if _vote_prompt_label != null:
		_vote_prompt_label.text = str(state.get("prompt", "Group Decision"))

	var is_tie: bool = bool(state.get("is_tie_revote", false))
	var round_num: int = int(state.get("round_number", 1))
	if _tie_banner_label != null:
		_tie_banner_label.visible = is_tie
		if is_tie:
			_tie_banner_label.text = "Tie detected! Re-voting Round %d with the exact same choices." % round_num

	if _player_votes_box != null:
		for c: Node in _player_votes_box.get_children():
			_player_votes_box.remove_child(c)
			c.queue_free()
		var eligible: Array = state.get("eligible_player_ids", []) as Array
		var votes_map: Dictionary = state.get("votes", {}) as Dictionary
		var opts: Array = state.get("options", []) as Array
		var coop: Node = _get_autoload("CoopSession")

		for pid_val: Variant in eligible:
			var pid: int = int(pid_val)
			var pname: String = "Player %d" % (pid + 1)
			if coop != null:
				var prof: Variant = coop.call("get_player", pid)
				if prof != null:
					pname = str(prof.get("display_name"))

			var row: HBoxContainer = HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			_player_votes_box.add_child(row)

			var status_lbl: Label = Label.new()
			status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			if votes_map.has(pid):
				var v_idx: int = int(votes_map[pid])
				var choice_name: String = str((opts[v_idx] as Dictionary).get("label", v_idx)) if (v_idx >= 0 and v_idx < opts.size()) else str(v_idx)
				status_lbl.text = "%s: Voted (%s)" % [pname, choice_name]
				status_lbl.add_theme_color_override("font_color", COLOR_GOOD)
			else:
				status_lbl.text = "%s: Waiting for vote..." % pname
				status_lbl.add_theme_color_override("font_color", COLOR_MUTED)
			row.add_child(status_lbl)

			if not votes_map.has(pid) and bool(state.get("is_active", false)):
				for o_idx: int in range(opts.size()):
					var opt_d: Dictionary = opts[o_idx] as Dictionary
					var btn: Button = Button.new()
					btn.text = str(opt_d.get("label", "Option %d" % (o_idx + 1)))
					btn.pressed.connect(func() -> void:
						cast_player_vote(pid, o_idx)
					)
					row.add_child(btn)

	if _vote_options_box != null:
		for c: Node in _vote_options_box.get_children():
			_vote_options_box.remove_child(c)
			c.queue_free()
		var opts_list: Array = state.get("options", []) as Array
		var counts: Dictionary = _vote_system.get_vote_counts()
		for opt_v: Variant in opts_list:
			if opt_v is Dictionary:
				var opt_d: Dictionary = opt_v as Dictionary
				var opt_id: String = str(opt_d.get("id", ""))
				var lbl: Label = Label.new()
				lbl.text = "• %s — %s (Votes: %d)" % [str(opt_d.get("label", "")), str(opt_d.get("description", "")), int(counts.get(opt_id, 0))]
				lbl.add_theme_color_override("font_color", COLOR_CREAM)
				lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				_vote_options_box.add_child(lbl)

	if is_inside_tree():
		ControllerUIHelper.apply_focus_visuals_recursive(_vote_panel)
		var v_focus: Control = ControllerUIHelper.grab_first_focus(_player_votes_box)
		if v_focus != null:
			(func() -> void:
				if is_instance_valid(v_focus) and v_focus.is_inside_tree() and v_focus.is_visible_in_tree():
					v_focus.grab_focus()
			).call_deferred()


func _build_ui() -> void:
	if _root != null:
		return

	_root = Control.new()
	_root.name = "DialogueRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	_backdrop = ColorRect.new()
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = COLOR_BACKDROP
	_root.add_child(_backdrop)

	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 80)
	margin.add_theme_constant_override("margin_right", 80)
	margin.add_theme_constant_override("margin_top", 48)
	margin.add_theme_constant_override("margin_bottom", 42)
	_root.add_child(margin)

	var layout: VBoxContainer = VBoxContainer.new()
	layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_theme_constant_override("separation", 16)
	margin.add_child(layout)

	# Upper stage / Group Voting panel
	var stage_spacer: Control = Control.new()
	stage_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(stage_spacer)

	_vote_panel = PanelContainer.new()
	_vote_panel.visible = false
	_vote_panel.add_theme_stylebox_override("panel", _make_box(COLOR_PANEL_SOLID, COLOR_BORDER, 10, 2, 18))
	layout.add_child(_vote_panel)

	var vote_vbox: VBoxContainer = VBoxContainer.new()
	vote_vbox.add_theme_constant_override("separation", 10)
	_vote_panel.add_child(vote_vbox)

	var vote_hdr: Label = Label.new()
	vote_hdr.text = "GROUP STORY VOTE"
	vote_hdr.add_theme_color_override("font_color", COLOR_GOLD)
	vote_hdr.add_theme_font_size_override("font_size", 18)
	vote_vbox.add_child(vote_hdr)

	_tie_banner_label = Label.new()
	_tie_banner_label.visible = false
	_tie_banner_label.add_theme_color_override("font_color", COLOR_WARN)
	_tie_banner_label.add_theme_font_size_override("font_size", 16)
	vote_vbox.add_child(_tie_banner_label)

	_vote_prompt_label = Label.new()
	_vote_prompt_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_vote_prompt_label.add_theme_color_override("font_color", COLOR_CREAM)
	_vote_prompt_label.add_theme_font_size_override("font_size", 17)
	vote_vbox.add_child(_vote_prompt_label)

	_vote_options_box = VBoxContainer.new()
	_vote_options_box.add_theme_constant_override("separation", 4)
	vote_vbox.add_child(_vote_options_box)

	_player_votes_box = VBoxContainer.new()
	_player_votes_box.add_theme_constant_override("separation", 6)
	vote_vbox.add_child(_player_votes_box)

	# Bottom Full-Screen Dialogue Box
	_dialogue_panel = PanelContainer.new()
	_dialogue_panel.custom_minimum_size = Vector2(0.0, 210.0)
	_dialogue_panel.add_theme_stylebox_override("panel", _make_box(COLOR_PANEL_TRANSPARENT, COLOR_BORDER, 10, 2, 18))
	layout.add_child(_dialogue_panel)

	var dlg_vbox: VBoxContainer = VBoxContainer.new()
	dlg_vbox.add_theme_constant_override("separation", 10)
	_dialogue_panel.add_child(dlg_vbox)

	var speaker_row: HBoxContainer = HBoxContainer.new()
	speaker_row.add_theme_constant_override("separation", 12)
	dlg_vbox.add_child(speaker_row)

	_speaker_label = Label.new()
	_speaker_label.add_theme_color_override("font_color", COLOR_GOLD)
	_speaker_label.add_theme_font_size_override("font_size", 22)
	speaker_row.add_child(_speaker_label)

	_role_label = Label.new()
	_role_label.add_theme_color_override("font_color", COLOR_MUTED)
	_role_label.add_theme_font_size_override("font_size", 15)
	speaker_row.add_child(_role_label)

	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	speaker_row.add_child(spacer)

	_progress_label = Label.new()
	_progress_label.add_theme_color_override("font_color", COLOR_MUTED)
	speaker_row.add_child(_progress_label)

	_body_label = RichTextLabel.new()
	_body_label.fit_content = false
	_body_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_label.add_theme_color_override("default_color", COLOR_CREAM)
	_body_label.add_theme_font_size_override("normal_font_size", 20)
	dlg_vbox.add_child(_body_label)

	var actions_row: HBoxContainer = HBoxContainer.new()
	actions_row.add_theme_constant_override("separation", 12)
	dlg_vbox.add_child(actions_row)

	_prompt_bar = ControllerUIHelper.build_prompt_bar([
		{"action": "ui_accept", "label": "Continue"},
		{"action": "skip_dialogue", "label": "Skip"},
		{"action": "ui_cancel", "label": "Close"},
	])
	actions_row.add_child(_prompt_bar)

	var action_spacer: Control = Control.new()
	action_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions_row.add_child(action_spacer)

	_skip_btn = Button.new()
	_skip_btn.text = "Skip Dialogue"
	_skip_btn.pressed.connect(skip_dialogue)
	ControllerUIHelper.apply_focus_visuals(_skip_btn)
	actions_row.add_child(_skip_btn)

	_next_btn = Button.new()
	_next_btn.text = "Continue"
	_next_btn.pressed.connect(advance_line)
	ControllerUIHelper.apply_focus_visuals(_next_btn)
	actions_row.add_child(_next_btn)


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
