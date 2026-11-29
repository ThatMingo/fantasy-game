class_name ControllerUIHelper
extends RefCounted
## Shared UI helper providing controller-matched button glyphs (PlayStation /
## Xbox / Steam / Keyboard), auto-updating prompt bars, clear golden focus
## styling, focus chains with SettingsManager wraparound, and first-focus grab.

const COLOR_CHIP_BG: Color = Color(0.18, 0.14, 0.10, 0.94)
const COLOR_CHIP_BORDER: Color = Color(0.86, 0.70, 0.34, 0.85)
const COLOR_GLYPH: Color = Color(0.98, 0.82, 0.34)
const COLOR_LABEL: Color = Color(0.94, 0.90, 0.80)
const COLOR_FOCUS_BORDER: Color = Color(1.0, 0.86, 0.32, 1.0)
const COLOR_FOCUS_BG: Color = Color(0.32, 0.24, 0.14, 0.96)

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
	"weapon_switch": "D-L/R",
	"drop_item": "D-Down",
	"pause": "Options",
	"map": "Create",
	"zoom": "L3/R3",
	"zoom_in": "R3",
	"zoom_out": "L3",
	"fast_forward": "L3+R3",
	"debug_menu": "Create+Options",
	"skip_dialogue": "△",
	"ui_accept": "✕",
	"ui_cancel": "○",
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
	"weapon_switch": "D-L/R",
	"drop_item": "D-Down",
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
	"weapon_switch": "D-L/R",
	"drop_item": "D-Down",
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


static func get_prompt(action: String) -> String:
	var fam: int = get_active_family()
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


static func format_action_hint(action: String, label: String) -> String:
	var glyph: String = get_prompt(action)
	if label.is_empty():
		return "[%s]" % glyph
	return "[%s] %s" % [glyph, label]


static func should_wrap_focus() -> bool:
	var sm: Node = _get_autoload("SettingsManager")
	if sm != null:
		return bool(sm.get("menu_wraparound"))
	return true


static func build_prompt_bar(actions: Array[Dictionary]) -> HBoxContainer:
	var bar: HBoxContainer = HBoxContainer.new()
	bar.name = "ControllerPromptBar"
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", 10)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.set_meta("_prompt_actions", actions.duplicate(true))

	_populate_prompt_bar(bar, actions)

	var ir: Node = _get_autoload("InputRouter")
	if ir != null and ir.has_signal("prompt_family_changed"):
		var cb: Callable = func(_family: int) -> void:
			if is_instance_valid(bar):
				var stored: Array = bar.get_meta("_prompt_actions", []) as Array
				var typed_actions: Array[Dictionary] = []
				for item: Variant in stored:
					if item is Dictionary:
						typed_actions.append(item as Dictionary)
				_populate_prompt_bar(bar, typed_actions)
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

		var glyph_lbl: Label = Label.new()
		glyph_lbl.text = "[%s]" % get_prompt(action_name)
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


static func make_focus_stylebox(corner_radius: int = 6) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = COLOR_FOCUS_BG
	sb.border_color = COLOR_FOCUS_BORDER
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(corner_radius)
	sb.content_margin_left = 8.0
	sb.content_margin_right = 8.0
	sb.content_margin_top = 5.0
	sb.content_margin_bottom = 5.0
	return sb


static func apply_focus_visuals(control: Control) -> void:
	if control == null or not is_instance_valid(control):
		return
	control.focus_mode = Control.FOCUS_ALL
	if control is Button:
		(control as Button).add_theme_stylebox_override("focus", make_focus_stylebox())


static func apply_focus_visuals_recursive(root: Node) -> void:
	if root == null or not is_instance_valid(root):
		return
	if root is BaseButton or root is HSlider or root is LineEdit:
		var ctrl: Control = root as Control
		if ctrl.focus_mode != Control.FOCUS_NONE:
			apply_focus_visuals(ctrl)
	for child: Node in root.get_children():
		apply_focus_visuals_recursive(child)


static func wire_focus_chain(controls: Array[Control], wrap: bool = true, vertical: bool = true) -> void:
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
		var prev_path: NodePath = cur.get_path_to(prev_ctrl) if (wrap or i > 0) and cur.is_inside_tree() and prev_ctrl.is_inside_tree() else NodePath("")
		var next_path: NodePath = cur.get_path_to(next_ctrl) if (wrap or i < count - 1) and cur.is_inside_tree() and next_ctrl.is_inside_tree() else NodePath("")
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


static func grab_first_focus(root: Control) -> Control:
	if root == null or not is_instance_valid(root):
		return null
	apply_focus_visuals_recursive(root)
	var focusables: Array[Control] = find_focusables(root)
	if focusables.is_empty():
		return null
	var target: Control = focusables[0]
	if target.is_inside_tree():
		target.grab_focus()
		target.call_deferred("grab_focus")
	return target


static func wire_scroll_containers_follow_focus(root: Node) -> void:
	if root == null or not is_instance_valid(root):
		return
	if root is ScrollContainer:
		(root as ScrollContainer).follow_focus = true
	for child: Node in root.get_children():
		wire_scroll_containers_follow_focus(child)
