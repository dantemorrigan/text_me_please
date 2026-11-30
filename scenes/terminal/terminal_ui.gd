class_name TerminalUI
extends RefCounted

const ASSETS := "res://assets/terminal/"
const SANS := preload("res://assets/terminal/fonts/DejaVuSans.ttf")
const BOLD := preload("res://assets/terminal/fonts/DejaVuSans-Bold.ttf")
const ITALIC := preload("res://assets/terminal/fonts/DejaVuSans-Oblique.ttf")
const MONO := preload("res://assets/menu/fonts/DejaVuSansMono.ttf")
const INK := Color("#e1e7d5")
const SOFT := Color("#b1c0b2")
const AMBER := Color("#e8c383")
const GREEN := Color("#abe0b2")
const RED := Color("#f5a19a")
const BLUE := Color("#add2dd")

static func make_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font = SANS
	theme.default_font_size = 15
	theme.set_color("font_color", "Label", INK)
	for properties in [
		["Button", "button", 8, 9],
		["TaskButton", "task_button", 6, 7],
		["QueueButton", "queue_row", 6, 8],
		["TabButton", "tab", 8, 8],
		["CloseButton", "close_button", 4, 5],
		["MinimizeButton", "minimize_button", 4, 5],
	]:
		var kind: String = properties[0]
		var group: String = properties[1]
		var margin: int = properties[2]
		var inset: int = properties[3]
		if kind != "Button":
			theme.set_type_variation(kind, "Button")
		for state in ["normal", "hover", "pressed", "disabled"]:
			theme.set_stylebox(state, kind, box(group + "_" + state, margin, inset))
		theme.set_stylebox("focus", kind, focus_box())
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		theme.set_color(state, "Button", INK)
	theme.set_color("font_disabled_color", "Button", Color("#91a294"))
	for state in ["normal", "read_only"]:
		theme.set_stylebox(state, "LineEdit", box("input_normal" if state == "normal" else "input_disabled", 7, 7))
	theme.set_stylebox("focus", "LineEdit", focus_box())
	theme.set_color("font_color", "LineEdit", INK)
	theme.set_color("font_placeholder_color", "LineEdit", SOFT)
	theme.set_color("caret_color", "LineEdit", INK)
	return theme


static func image(name: String) -> Texture2D:
	return load(ASSETS + "components/" + name + ".png") as Texture2D


static func icon(name: String, size: int = 16) -> Texture2D:
	return load("%sicons/%s_%d.png" % [ASSETS, name, size]) as Texture2D


static func box(name: String, edge: int = 8, inset: int = 8) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = image(name)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		style.set_texture_margin(side, edge)
		style.set_content_margin(side, inset)
	return style


static func focus_box() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.draw_center = false
	style.border_color = AMBER
	style.set_border_width_all(1)
	return style


static func panel(parent: Node, skin: String, edge: int = 8, inset: int = 8) -> PanelContainer:
	var result := PanelContainer.new()
	result.add_theme_stylebox_override("panel", box(skin, edge, inset))
	result.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(result)
	return result


static func column(parent: Node, gap: int = 6) -> VBoxContainer:
	var result := VBoxContainer.new()
	result.add_theme_constant_override("separation", gap)
	parent.add_child(result)
	return result


static func row(parent: Node, gap: int = 6) -> HBoxContainer:
	var result := HBoxContainer.new()
	result.add_theme_constant_override("separation", gap)
	parent.add_child(result)
	return result


static func label(parent: Node, text: String, size: int = 15, strong: bool = false) -> Label:
	var result := Label.new()
	result.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	result.text = text
	result.add_theme_font_size_override("font_size", size)
	if strong:
		result.add_theme_font_override("font", BOLD)
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(result)
	return result


static func wrapped(parent: Node, text: String, size: int = 15, strong: bool = false) -> Label:
	var result := label(parent, text, size, strong)
	result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return result


static func muted(parent: Node, text: String, size: int = 14) -> Label:
	var result := wrapped(parent, text, size)
	result.add_theme_color_override("font_color", SOFT)
	result.add_theme_font_override("font", ITALIC)
	return result


static func timestamp(parent: Node, text: String) -> Label:
	var result := label(parent, text, 12)
	result.add_theme_font_override("font", MONO)
	result.add_theme_color_override("font_color", SOFT)
	return result


static func status_color(status: String) -> Color:
	match status:
		"Available", "Verified", "Connected", "Acknowledged", "Unit Dispatched":
			return GREEN
		"En Route", "On Site", "Urgent":
			return RED
		"Returning", "Open", "Sent", "Ringing", "Unverified":
			return AMBER
		"Closed":
			return SOFT
		_:
			return INK


static func status_label(parent: Node, caption: String, status: String, size: int = 14) -> Label:
	var result := wrapped(parent, caption, size, true)
	result.add_theme_color_override("font_color", status_color(status))
	return result


static func emphasis(button: Button, color: Color = GREEN) -> void:
	button.add_theme_font_override("font", BOLD)
	for state in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		button.add_theme_color_override(state, color)


static func select(button: Button, skin: String, accent: Color = GREEN) -> void:
	button.add_theme_stylebox_override("normal", box(skin + "_selected", 8, 8))
	if skin == "queue_row":
		return
	emphasis(button, accent)
	var underline := ColorRect.new()
	underline.color = accent
	underline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(underline)
	underline.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	underline.offset_left = 4
	underline.offset_right = -4
	underline.offset_top = -3
	underline.offset_bottom = -1


static func button_content(button: Button, caption: String) -> MarginContainer:
	button.accessibility_name = caption
	button.tooltip_text = caption
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 9)
	margin.add_theme_constant_override("margin_right", 9)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 6)
	return margin


static func button(parent: Node, text: String, action: Callable, kind: String = "",
		pictogram: String = "", min_height: int = 32, icon_size: int = 16) -> Button:
	var result := Button.new()
	result.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	result.text = text
	result.custom_minimum_size.y = min_height
	result.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if not kind.is_empty():
		result.theme_type_variation = kind
	if not pictogram.is_empty():
		result.icon = icon(pictogram, icon_size)
	if action.is_valid():
		result.pressed.connect(action)
	parent.add_child(result)
	return result


static func field(parent: Node, hint: String, limit: int = 250) -> LineEdit:
	var result := LineEdit.new()
	result.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	result.placeholder_text = hint
	result.max_length = limit
	result.custom_minimum_size.y = 33
	result.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(result)
	return result


static func scrolling(parent: Node) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	parent.add_child(scroll)
	var body := column(scroll)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return body


static func place(control: Control, x: float, y: float, width: float, height: float) -> void:
	control.position = Vector2(x, y)
	control.size = Vector2(width, height)


static func clear(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()
