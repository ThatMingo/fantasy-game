class_name ControllerUIHelper
extends RefCounted
## Shared UI helper providing controller-matched button glyphs (PlayStation /
## Xbox / Steam / Keyboard), auto-updating prompt bars, clear golden focus
## styling, focus chains with SettingsManager wraparound, and first-focus grab.

const COLOR_CHIP_BG: Color = Color(0.13, 0.12, 0.14, 0.94)
const COLOR_CHIP_BORDER: Color = Color(0.86, 0.72, 0.38, 0.84)
const COLOR_GLYPH: Color = Color(0.98, 0.84, 0.36)
const COLOR_LABEL: Color = Color(0.95, 0.91, 0.82)
const COLOR_PANEL_SLATE: Color = Color(0.11, 0.10, 0.12, 0.96)
const COLOR_CARD_SLATE: Color = Color(0.17, 0.15, 0.17, 0.94)
const COLOR_BORDER_GOLD: Color = Color(0.86, 0.72, 0.38, 0.88)
const COLOR_BORDER_SUBTLE: Color = Color(0.56, 0.48, 0.36, 0.56)
const COLOR_SHADOW: Color = Color(0.02, 0.02, 0.03, 0.48)
const COLOR_BTN_NORMAL: Color = Color(0.19, 0.16, 0.18, 0.95)
const COLOR_BTN_HOVER: Color = Color(0.26, 0.22, 0.21, 0.98)
const COLOR_BTN_PRESSED: Color = Color(0.35, 0.27, 0.17, 1.0)
const COLOR_BTN_DISABLED: Color = Color(0.13, 0.12, 0.14, 0.60)
const COLOR_FOCUS_BORDER: Color = Color(1.0, 0.86, 0.34, 1.0)
const COLOR_FOCUS_BG: Color = Color(0.32, 0.25, 0.15, 0.98)

static var _suppress_nav_sfx_until_msec: int = 0

const PLAYSTATION_PROMPTS: Dictionary = {
	"attack": "□",
	"heavy_attack": "R2",
	"dodge": "✕",
	"sprint": "Hold ✕",
	"block": "L1",
	"ability_1": "R1",
	"ability_2": "L2",
	"synergy": "R1+L2",
	"interact": "△",
	"potion": "D-Up",
	"weapon_switch": "○",
	"drop_item": "L1+D-Down",
	"open_inventory": "D-Down",
	"open_character": "D-Left",
	"open_abilities": "D-Right",
	"pause": "Options",
	"map": "Create / Touchpad",
	"zoom": "L3/R3",
	"zoom_in": "R3",
	"zoom_out": "L3",
	"fast_forward": "L3+R3",
	"debug_menu": "Create+Options",
	"skip_dialogue": "△",
	"ui_accept": "✕",
	"ui_cancel": "○",
	"ui_secondary": "□",
	"ui_tertiary": "△",
	"ui_up": "D-Up",
	"ui_down": "D-Down",
	"ui_left": "D-Left",
	"ui_right": "D-Right",
	"ui_nav": "D-Pad / L-Stick",
	"ui_tab_prev": "L1",
	"ui_tab_next": "R1",
	"ui_tabs": "L1/R1",
	"move": "L-Stick",
	"aim": "R-Stick",
}

const XBOX_PROMPTS: Dictionary = {
	"attack": "X",
	"heavy_attack": "RT",
	"dodge": "A",
	"sprint": "Hold A",
	"block": "LB",
	"ability_1": "RB",
	"ability_2": "LT",
	"synergy": "RB+LT",
	"interact": "Y",
	"potion": "D-Up",
	"weapon_switch": "B",
	"drop_item": "LB+D-Down",
	"open_inventory": "D-Down",
	"open_character": "D-Left",
	"open_abilities": "D-Right",
	"pause": "Menu",
	"map": "View",
	"zoom": "LS/RS",
	"zoom_in": "RS",
	"zoom_out": "LS",
	"fast_forward": "LS+RS",
	"debug_menu": "View+Menu",
	"skip_dialogue": "Y",
	"ui_accept": "A",
	"ui_cancel": "B",
	"ui_secondary": "X",
	"ui_tertiary": "Y",
	"ui_up": "D-Up",
	"ui_down": "D-Down",
	"ui_left": "D-Left",
	"ui_right": "D-Right",
	"ui_nav": "D-Pad / LS",
	"ui_tab_prev": "LB",
	"ui_tab_next": "RB",
	"ui_tabs": "LB/RB",
	"move": "LS",
	"aim": "RS",
}

const STEAM_PROMPTS: Dictionary = {
	"attack": "X",
	"heavy_attack": "R2",
	"dodge": "A",
	"sprint": "Hold A",
	"block": "L1",
	"ability_1": "R1",
	"ability_2": "L2",
	"synergy": "R1+L2",
	"interact": "Y",
	"potion": "D-Up",
	"weapon_switch": "B",
	"drop_item": "L1+D-Down",
	"open_inventory": "D-Down",
	"open_character": "D-Left",
	"open_abilities": "D-Right",
	"pause": "☰",
	"map": "⧉",
	"zoom": "L3/R3",
	"zoom_in": "R3",
	"zoom_out": "L3",
	"fast_forward": "L3+R3",
	"debug_menu": "⧉+☰",
	"skip_dialogue": "Y",
	"ui_accept": "A",
	"ui_cancel": "B",
	"ui_secondary": "X",
	"ui_tertiary": "Y",
	"ui_up": "D-Up",
	"ui_down": "D-Down",
	"ui_left": "D-Left",
	"ui_right": "D-Right",
	"ui_nav": "D-Pad / L-Stick",
	"ui_tab_prev": "L1",
	"ui_tab_next": "R1",
	"ui_tabs": "L1/R1",
	"move": "L-Stick",
	"aim": "R-Stick",
}

const KEYBOARD_PROMPTS: Dictionary = {
	"attack": "J",
	"heavy_attack": "Z",
	"dodge": "Space",
	"sprint": "Hold Space",
	"block": "L",
	"ability_1": "Q",
	"ability_2": "E",
	"synergy": "Q+E",
	"interact": "F",
	"potion": "R",
	"weapon_switch": "Tab",
	"drop_item": "G",
	"open_inventory": "I",
	"open_character": "C",
	"open_abilities": "K",
	"pause": "Esc",
	"map": "M",
	"zoom": "-/=",
	"zoom_in": "=",
	"zoom_out": "-",
	"fast_forward": "T",
	"debug_menu": "F12",
	"skip_dialogue": "X",
	"ui_accept": "Enter",
	"ui_cancel": "Esc",
	"ui_secondary": "G",
	"ui_tertiary": "X",
	"ui_up": "↑",
	"ui_down": "↓",
	"ui_left": "←",
	"ui_right": "→",
	"ui_nav": "Arrows",
	"ui_tab_prev": "[",
	"ui_tab_next": "]",
	"ui_tabs": "[/]",
	"move": "WASD",
	"aim": "Move",
}


static func _get_autoload(node_name: String) -> Node:
	var ml: MainLoop = Engine.get_main_loop()
	if ml is SceneTree:
		var st: SceneTree = ml as SceneTree
		if st.root != null:
			return st.root.get_node_or_null(node_name)
	return null


static func get_active_family() -> int:
	var ir: Node = _get_autoload("InputRouter")
	if ir != null and ir.has_method("get_prompt_family"):
		return int(ir.call("get_prompt_family"))
	return 3 # KEYBOARD fallback


static func get_player_family(player_id: int) -> int:
	var ir: Node = _get_autoload("InputRouter")
	if ir != null and ir.has_method("get_player_prompt_family"):
		return int(ir.call("get_player_prompt_family", player_id))
	return get_active_family()


static func get_device_family(device_id: int) -> int:
	var ir: Node = _get_autoload("InputRouter")
	if ir != null and ir.has_method("get_device_prompt_family"):
		return int(ir.call("get_device_prompt_family", device_id))
	return get_active_family()


static func get_prompt_for_family(action: String, fam: int) -> String:
	var table: Dictionary = KEYBOARD_PROMPTS
	match fam:
		0: # InputRouter.PromptFamily.PLAYSTATION
			table = PLAYSTATION_PROMPTS
		1: # InputRouter.PromptFamily.XBOX
			table = XBOX_PROMPTS
		2: # InputRouter.PromptFamily.STEAM
			table = STEAM_PROMPTS
		_:
			table = KEYBOARD_PROMPTS
	if table.has(action):
		return str(table[action])
	if PLAYSTATION_PROMPTS.has(action):
		return str(PLAYSTATION_PROMPTS[action])
	return action.capitalize()


static func get_prompt(action: String) -> String:
	return get_prompt_for_family(action, get_active_family())


static func get_prompt_for_player(action: String, player_id: int) -> String:
	return get_prompt_for_family(action, get_player_family(player_id))


static func get_prompt_for_device(action: String, device_id: int) -> String:
	return get_prompt_for_family(action, get_device_family(device_id))


static func format_action_hint(action: String, label: String) -> String:
	var glyph: String = get_prompt(action)
	if label.is_empty():
		return "[%s]" % glyph
	return "[%s] %s" % [glyph, label]


static func format_action_hint_for_player(action: String, label: String, player_id: int) -> String:
	var glyph: String = get_prompt_for_player(action, player_id)
	if label.is_empty():
		return "[%s]" % glyph
	return "[%s] %s" % [glyph, label]


static func should_wrap_focus() -> bool:
	var sm: Node = _get_autoload("SettingsManager")
	if sm != null:
		return bool(sm.get("menu_wraparound"))
	return true


static func build_prompt_bar(actions: Array[Dictionary]) -> HBoxContainer:
	return _build_prompt_bar_internal(actions, -1, false)


static func build_prompt_bar_for_player(actions: Array[Dictionary], player_id: int) -> HBoxContainer:
	return _build_prompt_bar_internal(actions, player_id, false)


static func build_prompt_bar_for_device(actions: Array[Dictionary], device_id: int) -> HBoxContainer:
	return _build_prompt_bar_internal(actions, device_id, true)


static func _build_prompt_bar_internal(actions: Array[Dictionary], owner_id: int, is_device: bool) -> HBoxContainer:
	var bar: HBoxContainer = HBoxContainer.new()
	bar.name = "ControllerPromptBar"
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", 10)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.set_meta("_prompt_actions", actions.duplicate(true))
	bar.set_meta("_prompt_owner_id", owner_id)
	bar.set_meta("_prompt_is_device", is_device)

	_populate_prompt_bar(bar, actions)

	var ir: Node = _get_autoload("InputRouter")
	if ir != null:
		var refresh_fn: Callable = func() -> void:
			if is_instance_valid(bar):
				var stored: Array = bar.get_meta("_prompt_actions", []) as Array
				var typed_actions: Array[Dictionary] = []
				for item: Variant in stored:
					if item is Dictionary:
						typed_actions.append(item as Dictionary)
				_populate_prompt_bar(bar, typed_actions)
		if is_device and ir.has_signal("device_prompt_family_changed"):
			var dev_cb: Callable = func(dev_id: int, _fam: int) -> void:
				if dev_id == owner_id:
					refresh_fn.call()
			ir.connect("device_prompt_family_changed", dev_cb)
			bar.tree_exiting.connect(func() -> void:
				if is_instance_valid(ir) and ir.is_connected("device_prompt_family_changed", dev_cb):
					ir.disconnect("device_prompt_family_changed", dev_cb)
			)
		elif owner_id >= 0 and ir.has_signal("player_prompt_family_changed"):
			var pid_cb: Callable = func(pid: int, _fam: int) -> void:
				if pid == owner_id:
					refresh_fn.call()
			ir.connect("player_prompt_family_changed", pid_cb)
			bar.tree_exiting.connect(func() -> void:
				if is_instance_valid(ir) and ir.is_connected("player_prompt_family_changed", pid_cb):
					ir.disconnect("player_prompt_family_changed", pid_cb)
			)
		elif ir.has_signal("prompt_family_changed"):
			var cb: Callable = func(_family: int) -> void:
				refresh_fn.call()
			ir.connect("prompt_family_changed", cb)
			bar.tree_exiting.connect(func() -> void:
				if is_instance_valid(ir) and ir.is_connected("prompt_family_changed", cb):
					ir.disconnect("prompt_family_changed", cb)
			)
	return bar


static func update_prompt_bar(bar: HBoxContainer, actions: Array[Dictionary]) -> void:
	if bar == null or not is_instance_valid(bar):
		return
	bar.set_meta("_prompt_actions", actions.duplicate(true))
	_populate_prompt_bar(bar, actions)


static func _populate_prompt_bar(bar: HBoxContainer, actions: Array[Dictionary]) -> void:
	for child: Node in bar.get_children():
		bar.remove_child(child)
		child.queue_free()

	var owner_id: int = int(bar.get_meta("_prompt_owner_id", -1))
	var is_device: bool = bool(bar.get_meta("_prompt_is_device", false))

	for entry: Dictionary in actions:
		var action_name: String = str(entry.get("action", ""))
		var label_text: String = str(entry.get("label", ""))
		if action_name.is_empty():
			continue

		var chip: PanelContainer = PanelContainer.new()
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb: StyleBoxFlat = StyleBoxFlat.new()
		sb.bg_color = COLOR_CHIP_BG
		sb.border_color = COLOR_CHIP_BORDER
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(5)
		sb.content_margin_left = 7.0
		sb.content_margin_right = 7.0
		sb.content_margin_top = 2.0
		sb.content_margin_bottom = 2.0
		chip.add_theme_stylebox_override("panel", sb)

		var row: HBoxContainer = HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 5)
		chip.add_child(row)

		var prompt_str: String = get_prompt(action_name)
		if is_device and owner_id >= 0:
			prompt_str = get_prompt_for_device(action_name, owner_id)
		elif owner_id >= 0:
			prompt_str = get_prompt_for_player(action_name, owner_id)

		var glyph_lbl: Label = Label.new()
		glyph_lbl.text = "[%s]" % prompt_str
		glyph_lbl.add_theme_font_size_override("font_size", 11)
		glyph_lbl.add_theme_color_override("font_color", COLOR_GLYPH)
		row.add_child(glyph_lbl)

		if not label_text.is_empty():
			var desc_lbl: Label = Label.new()
			desc_lbl.text = label_text
			desc_lbl.add_theme_font_size_override("font_size", 11)
			desc_lbl.add_theme_color_override("font_color", COLOR_LABEL)
			row.add_child(desc_lbl)

		bar.add_child(chip)


static func play_ui_sfx(sfx_key: String) -> void:
	var eb: Node = _get_autoload("EventBus")
	if eb != null and eb.has_signal("sfx_requested"):
		eb.emit_signal("sfx_requested", sfx_key, Vector3.ZERO)


static func animate_modal_open(panel: Control, duration: float = 0.14) -> void:
	if panel == null or not is_instance_valid(panel):
		return
	_suppress_nav_sfx_until_msec = Time.get_ticks_msec() + 90
	var sm: Node = _get_autoload("SettingsManager")
	var reduced: bool = bool(sm.get("reduced_motion")) if sm != null else false
	if reduced or not panel.is_inside_tree():
		panel.modulate.a = 1.0
		panel.scale = Vector2.ONE
		return
	if panel.size.x > 1.0 and panel.size.y > 1.0:
		panel.pivot_offset = panel.size * 0.5
	panel.modulate.a = 0.0
	panel.scale = Vector2(0.965, 0.965)
	var tw: Tween = panel.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_parallel(true)
	tw.set_trans(Tween.TRANS_QUAD)
	tw.set_ease(Tween.EASE_OUT)
	tw.tween_property(panel, "modulate:a", 1.0, duration)
	tw.tween_property(panel, "scale", Vector2.ONE, duration)


static func make_panel_style(
	border_color: Color = COLOR_BORDER_GOLD,
	bg_color: Color = COLOR_PANEL_SLATE,
	corner_radius: int = 10,
	padding_h: float = 14.0,
	padding_v: float = 12.0,
	border_w: int = 2
) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.border_color = border_color
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(corner_radius)
	sb.content_margin_left = padding_h
	sb.content_margin_right = padding_h
	sb.content_margin_top = padding_v
	sb.content_margin_bottom = padding_v
	sb.shadow_color = COLOR_SHADOW
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0.0, 3.0)
	return sb


static func make_card_style(
	border_color: Color = COLOR_BORDER_SUBTLE,
	bg_color: Color = COLOR_CARD_SLATE,
	corner_radius: int = 8
) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.border_color = border_color
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(corner_radius)
	sb.content_margin_left = 10.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 8.0
	sb.shadow_color = Color(0.02, 0.02, 0.03, 0.30)
	sb.shadow_size = 3
	sb.shadow_offset = Vector2(0.0, 1.5)
	return sb


static func make_button_style(
	bg_color: Color,
	border_color: Color,
	corner_radius: int = 7,
	border_w: int = 1
) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.border_color = border_color
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(corner_radius)
	sb.content_margin_left = 10.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 6.0
	return sb


static func make_focus_stylebox(corner_radius: int = 7) -> StyleBoxFlat:
	return make_button_style(COLOR_FOCUS_BG, COLOR_FOCUS_BORDER, corner_radius, 2)


static func apply_focus_visuals(control: Control) -> void:
	if control == null or not is_instance_valid(control):
		return
	control.focus_mode = Control.FOCUS_ALL
	if control is Button:
		var btn: Button = control as Button
		if not bool(btn.get_meta("_styled_ui_button", false)):
			btn.set_meta("_styled_ui_button", true)
			btn.add_theme_stylebox_override("normal", make_button_style(COLOR_BTN_NORMAL, COLOR_BORDER_SUBTLE, 7, 1))
			btn.add_theme_stylebox_override("hover", make_button_style(COLOR_BTN_HOVER, COLOR_BORDER_GOLD, 7, 1))
			btn.add_theme_stylebox_override("pressed", make_button_style(COLOR_BTN_PRESSED, COLOR_FOCUS_BORDER, 7, 2))
			btn.add_theme_stylebox_override("disabled", make_button_style(COLOR_BTN_DISABLED, Color(0.35, 0.32, 0.30, 0.35), 7, 1))
			btn.add_theme_stylebox_override("focus", make_focus_stylebox())
			btn.add_theme_color_override("font_color", COLOR_LABEL)
			btn.add_theme_color_override("font_hover_color", Color(1.0, 0.96, 0.84))
			btn.add_theme_color_override("font_focus_color", Color(1.0, 0.96, 0.84))
			btn.add_theme_color_override("font_disabled_color", Color(0.60, 0.56, 0.52, 0.72))
		else:
			btn.add_theme_stylebox_override("focus", make_focus_stylebox())
	if not bool(control.get_meta("_ui_sfx_wired", false)):
		control.set_meta("_ui_sfx_wired", true)
		control.focus_entered.connect(func() -> void:
			if Time.get_ticks_msec() > _suppress_nav_sfx_until_msec and is_instance_valid(control) and control.is_visible_in_tree():
				play_ui_sfx("ui_nav")
		)
		if control is BaseButton:
			var base_btn: BaseButton = control as BaseButton
			base_btn.pressed.connect(func() -> void:
				var is_cancel: bool = false
				if base_btn is Button:
					var lower_t: String = (base_btn as Button).text.to_lower()
					if lower_t.begins_with("close") or lower_t.begins_with("cancel") or lower_t.begins_with("back") or lower_t.begins_with("resume"):
						is_cancel = true
				play_ui_sfx("ui_cancel" if is_cancel else "ui_confirm")
			)


static func apply_focus_visuals_recursive(root: Node) -> void:
	if root == null or not is_instance_valid(root):
		return
	if root is BaseButton or root is HSlider or root is LineEdit:
		var ctrl: Control = root as Control
		if ctrl.focus_mode != Control.FOCUS_NONE:
			apply_focus_visuals(ctrl)
	for child: Node in root.get_children():
		apply_focus_visuals_recursive(child)


static func wire_focus_chain(controls: Array[Control], enable_wrap: bool = true, vertical: bool = true) -> void:
	var active: Array[Control] = []
	for ctrl: Control in controls:
		if ctrl == null or not is_instance_valid(ctrl) or not ctrl.visible:
			continue
		if ctrl is BaseButton and (ctrl as BaseButton).disabled:
			continue
		ctrl.focus_mode = Control.FOCUS_ALL
		if ctrl is Button:
			(ctrl as Button).add_theme_stylebox_override("focus", make_focus_stylebox())
		active.append(ctrl)

	if active.is_empty():
		return

	var count: int = active.size()
	for i: int in range(count):
		var cur: Control = active[i]
		var prev_ctrl: Control = active[(i - 1 + count) % count]
		var next_ctrl: Control = active[(i + 1) % count]
		var prev_path: NodePath = cur.get_path_to(prev_ctrl) if (enable_wrap or i > 0) and cur.is_inside_tree() and prev_ctrl.is_inside_tree() else NodePath("")
		var next_path: NodePath = cur.get_path_to(next_ctrl) if (enable_wrap or i < count - 1) and cur.is_inside_tree() and next_ctrl.is_inside_tree() else NodePath("")
		if vertical:
			cur.focus_neighbor_top = prev_path
			cur.focus_neighbor_bottom = next_path
			cur.focus_previous = prev_path
			cur.focus_next = next_path
		else:
			cur.focus_neighbor_left = prev_path
			cur.focus_neighbor_right = next_path
			cur.focus_previous = prev_path
			cur.focus_next = next_path


static func find_focusables(root: Node) -> Array[Control]:
	var result: Array[Control] = []
	_collect_focusables(root, result)
	return result


static func _collect_focusables(node: Node, out: Array[Control]) -> void:
	if node == null or not is_instance_valid(node):
		return
	if node is Control:
		var ctrl: Control = node as Control
		if not ctrl.visible:
			return
		var is_interactive: bool = (ctrl is BaseButton) or (ctrl is HSlider) or (ctrl is LineEdit)
		if is_interactive and ctrl.focus_mode != Control.FOCUS_NONE:
			var disabled: bool = (ctrl is BaseButton) and (ctrl as BaseButton).disabled
			if not disabled:
				out.append(ctrl)
	for child: Node in node.get_children():
		_collect_focusables(child, out)


static func safe_grab_focus(target: Control) -> void:
	if target == null or not is_instance_valid(target):
		return
	if target.is_inside_tree() and target.is_visible_in_tree():
		target.grab_focus()
		var tid: int = target.get_instance_id()
		(func() -> void:
			var obj: Object = instance_from_id(tid)
			if obj != null and is_instance_valid(obj) and obj is Control:
				var ctrl: Control = obj as Control
				if ctrl.is_inside_tree() and ctrl.is_visible_in_tree():
					ctrl.grab_focus()
		).call_deferred()


static func grab_first_focus(root: Control) -> Control:
	if root == null or not is_instance_valid(root):
		return null
	_suppress_nav_sfx_until_msec = Time.get_ticks_msec() + 80
	apply_focus_visuals_recursive(root)
	var focusables: Array[Control] = find_focusables(root)
	if focusables.is_empty():
		return null
	var target: Control = focusables[0]
	safe_grab_focus(target)
	return target


static func wire_scroll_containers_follow_focus(root: Node) -> void:
	if root == null or not is_instance_valid(root):
		return
	if root is ScrollContainer:
		(root as ScrollContainer).follow_focus = true
	for child: Node in root.get_children():
		wire_scroll_containers_follow_focus(child)
