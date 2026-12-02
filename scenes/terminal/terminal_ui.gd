class_name TerminalUI
extends RefCounted

const ASSETS := "res://assets/terminal/"
const SANS := preload("res://assets/terminal/fonts/SourceSans3-Regular.ttf")
const BOLD := preload("res://assets/terminal/fonts/SourceSans3-Bold.ttf")
const ITALIC := preload("res://assets/terminal/fonts/SourceSans3-Italic.ttf")
const MONO := preload("res://assets/terminal/fonts/SourceSans3-Regular.ttf")
## The one palette of the terminal UI. Base tones keep the green phosphor look; accents carry
## meaning and are the same everywhere: RED urgent/danger, AMBER attention/waiting, GREEN done or
## the main action, BLUE information/calls, CYAN the pointer (hover), VIOLET personal life.
const INK := Color("#e6ecdb")
const SOFT := Color("#bccbbd")
const AMBER := Color("#f0c477")
const GREEN := Color("#9fe6a8")
const RED := Color("#ff9a8f")
const BLUE := Color("#a9d8f2")
const CYAN := Color("#8fe3e0")
const VIOLET := Color("#c9b3ef")
## How far a coloured button leans to its accent, per state.
const TINT := {"normal": 0.40, "hover": 0.55, "pressed": 0.28}
const HOVER_GLOW := Color(1.28, 1.34, 1.32)
const PRESS_SCALE := 0.94
const BADGE_INSET := &"badge_inset"
const BUTTON_STYLES := ["normal", "hover", "pressed", "disabled"]


static func case_priority(record: Dictionary) -> String:
	match record.get("priority", ""):
		"urgent":
			return L10n.t("Срочная")
		"routine":
			return L10n.t("Обычная")
		"shift":
			return L10n.t("На эту смену")
	return ""


static func case_marker(record: Dictionary) -> Array:
	match record.get("resolution", ""):
		"resolved":
			return [L10n.t("Выполнено"), GREEN]
		"false_call_declined":
			return [L10n.t("Отклонён"), RED]
		"wrong_crew", "failed":
			return [L10n.t("Провалена"), RED]
		"expired":
			return [L10n.t("Просрочена"), RED]
		"handoff":
			return [L10n.t("Перенесена"), BLUE]
		"missed":
			return [L10n.t("Не решена"), AMBER]
	var status: String = record.get("status", "")
	if status == "Closed":
		return [TranslationServer.translate(status), SOFT]
	var priority := case_priority(record)
	if priority.is_empty():
		return [TranslationServer.translate(status), status_color(status)]
	match record.get("priority"):
		"urgent":
			return [priority, RED]
		"routine":
			return [priority, BLUE]
	return [priority, AMBER]


static func phone_entry(parent: Node, entry: Dictionary, party: String, address: String, compact: bool = false) -> void:
	var incoming: bool = entry.role != "Dispatcher"
	var role := str(TranslationServer.translate(entry.role))
	if entry.role == "Resident" and not party.is_empty():
		role = party
	elif not incoming:
		role = L10n.t("Вы · диспетчер")
	var accent := BLUE if incoming else GREEN
	var card := panel(parent, "message_resident" if incoming else "message_dispatcher", 6, 4 if compact else 6)
	var body := column(card, 3)
	var meta := row(body, 5)
	var speaker := label(meta, role, 12 if compact else 13, true)
	speaker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	speaker.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	speaker.add_theme_color_override("font_color", accent)
	timestamp(meta, entry.time)
	address_text(body, entry.text, address, 14 if compact else 16)


## A resident's message with the case address picked out in bold amber, the same in phone
## transcripts and text chats. Returns a RichTextLabel when the address was found, else a plain label.
static func address_text(parent: Node, value: String, address: String, text_size: int, font: Font = null) -> Control:
	var span := address_span(value, address)
	if span.y <= 0:
		var plain := wrapped(parent, value, text_size)
		if font != null:
			plain.add_theme_font_override("font", font)
		return plain
	var message := RichTextLabel.new()
	message.fit_content = true
	message.scroll_active = false
	message.mouse_filter = Control.MOUSE_FILTER_IGNORE
	message.add_theme_font_override("normal_font", font if font != null else SANS)
	message.add_theme_font_override("bold_font", BOLD)
	message.add_theme_font_size_override("normal_font_size", GameSettings.font(text_size))
	message.add_theme_font_size_override("bold_font_size", GameSettings.font(text_size))
	message.add_theme_color_override("default_color", INK)
	parent.add_child(message)
	message.add_text(value.substr(0, span.x))
	message.push_color(AMBER)
	message.push_bold()
	message.add_text(value.substr(span.x, span.y))
	message.pop()
	message.pop()
	message.add_text(value.substr(span.x + span.y))
	return message


## Where the address sits in a message: (start, length), length 0 when it is not there. Exact
## match first; then the same street and house number in the other order or without the comma
## ("14 Maple Street" / "Maple Street, 14" / "Мейпл-стрит 14").
static func address_span(value: String, address: String) -> Vector2i:
	address = address.strip_edges()
	if address.is_empty() or value.is_empty():
		return Vector2i.ZERO
	var at := value.findn(address)
	if at >= 0:
		return Vector2i(at, address.length())
	var parts := RegEx.create_from_string("^(\\d+\\w?)\\s+(.+)$|^(.+?),?\\s+(\\d+\\w?)$").search(address)
	if parts == null:
		return Vector2i.ZERO
	var number := parts.get_string(1) if not parts.get_string(1).is_empty() else parts.get_string(4)
	var street := parts.get_string(2) if not parts.get_string(2).is_empty() else parts.get_string(3)
	var street_re := ""
	for character in street:
		street_re += ("\\" + character) if character in ".^$*+?()[]{}|\\/-" else character
	var pattern := "(?i)(?:%s,?\\s+%s|%s,?\\s+%s)(?!\\d)" % [street_re, number, number, street_re]
	var found := RegEx.create_from_string(pattern).search(value)
	if found == null:
		return Vector2i.ZERO
	return Vector2i(found.get_start(), found.get_end() - found.get_start())


static func make_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font = SANS
	theme.default_font_size = GameSettings.font(15)
	# Taskbar buttons have fixed widths, so they keep the base size whatever the text size setting.
	theme.set_font_size("font_size", "TaskButton", 15)
	theme.set_color("font_color", "Label", INK)
	for properties in [
		["Button", "button", 8, 9],
		["CallButton", "button", 6, 5],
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
		# The pointer and the press show in colour: a cool glow on hover, a warm one when pressed.
		theme.set_stylebox("hover", kind, tinted_box(group + "_hover", CYAN, 0.34, margin, inset))
		theme.set_stylebox("pressed", kind, tinted_box(group + "_pressed", AMBER, 0.22, margin, inset))
		theme.set_stylebox("focus", kind, focus_box())
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		theme.set_color(state, "Button", INK)
	theme.set_color("font_hover_color", "Button", Color("#f7fbef"))
	theme.set_color("font_disabled_color", "Button", Color("#8e9b90"))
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


static var _tints := {}


## A component texture recoloured toward an accent: the fill leans by `amount`, the light bevel
## edge twice as much, so a coloured button keeps the terminal relief and reads at a glance.
static func tinted_box(name: String, accent: Color, amount: float, edge: int = 8, inset: int = 8) -> StyleBoxTexture:
	var key := "%s|%s|%.2f" % [name, accent.to_html(false), amount]
	if not _tints.has(key):
		var source := image(name)
		var picture := source.get_image() if source != null else null
		if picture == null:
			return box(name, edge, inset)
		picture = picture.duplicate()
		if picture.is_compressed():
			picture.decompress()
		picture.convert(Image.FORMAT_RGBA8)
		for y in picture.get_height():
			for x in picture.get_width():
				var pixel := picture.get_pixel(x, y)
				var lean := amount * (2.2 if pixel.get_luminance() > 0.42 else 1.0)
				var mixed := pixel.lerp(accent * Color(0.62, 0.62, 0.62, 1.0), clampf(lean, 0.0, 0.9))
				mixed.a = pixel.a
				picture.set_pixel(x, y, mixed)
		_tints[key] = ImageTexture.create_from_image(picture)
	var style := box(name, edge, inset)
	style.texture = _tints[key]
	return style


static func window_chrome() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#344b55")
	style.border_color = Color("#76909a")
	style.set_border_width_all(1)
	style.shadow_color = Color("#17292b")
	style.shadow_size = 1
	style.shadow_offset = Vector2(0, 1)
	for side in [SIDE_LEFT, SIDE_RIGHT]:
		style.set_content_margin(side, 6)
	for side in [SIDE_TOP, SIDE_BOTTOM]:
		style.set_content_margin(side, 3)
	return style


static func focus_box() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.draw_center = false
	style.border_color = AMBER
	style.set_border_width_all(1)
	return style


static func panel(parent: Node, skin: String, edge: int = 8, inset: int = 8) -> PanelContainer:
	var result := PanelContainer.new()
	# Section headings lean blue-green so the hierarchy (window → section → content) reads at once.
	var style := tinted_box(skin, CYAN, 0.30, edge, inset) if skin == "section_header" else box(skin, edge, inset)
	result.add_theme_stylebox_override("panel", style)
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
	result.add_theme_font_size_override("font_size", GameSettings.font(size))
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
		"En Route", "On Site", "Urgent", "Declined":
			return RED
		"Returning", "Open", "Sent", "Ringing", "Unverified":
			return AMBER
		"Closed", "Cancelled":
			return SOFT
		_:
			return INK


static func status_label(parent: Node, caption: String, status: String, size: int = 14) -> Label:
	var result := wrapped(parent, caption, size, true)
	result.add_theme_color_override("font_color", status_color(status))
	return result


## Bold accent text; with `fill` the button body takes the accent too (green = do it, red = danger,
## amber = careful, blue = look/inform), so the main action of a screen stands out.
static func emphasis(button: Button, color: Color = GREEN, fill: bool = true) -> void:
	button.add_theme_font_override("font", BOLD)
	for state in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		button.add_theme_color_override(state, color.lightened(0.12) if state == "font_hover_color" else color)
	var group := _skin_group(button)
	if not fill or group.is_empty() or color.is_equal_approx(INK):
		return
	for state in TINT:
		var style := tinted_box(group + "_" + state, color, TINT[state], 8, 9 if group == "button" else 7)
		if state == "normal":
			set_button_normal_style(button, style)
		else:
			_set_state_style(button, state, style)


static func _skin_group(button: Button) -> String:
	match button.theme_type_variation:
		&"", &"Button", &"CallButton":
			return "button"
		&"TaskButton":
			return "task_button"
		&"TabButton":
			return "tab"
	return ""


static func _set_state_style(button: Button, state: String, style: StyleBox) -> void:
	var padding: float = button.get_meta(BADGE_INSET, 0.0)
	if padding > 0.0:
		var styles: Dictionary = button.get_meta(&"badge_styles", {})
		styles[state] = style
		button.set_meta(&"badge_styles", styles)
		_apply_button_inset(button, state, style, padding)
	else:
		button.add_theme_stylebox_override(state, style)


## A coloured edge on the left of a list row: the row's status at a glance (urgent, waiting, done).
static func stripe(button: Control, color: Color) -> void:
	var bar := button.get_node_or_null(^"StatusStripe") as ColorRect
	if bar == null:
		bar = ColorRect.new()
		bar.name = "StatusStripe"
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(bar)
		bar.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
		bar.offset_left = 1
		bar.offset_right = 6
		bar.offset_top = 1
		bar.offset_bottom = -1
		var wash := ColorRect.new()
		wash.name = "StatusWash"
		wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(wash)
		button.move_child(wash, 0)
		wash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bar.color = color
	(button.get_node(^"StatusWash") as ColorRect).color = Color(color, 0.10)


## Soft response to the pointer and to presses: the button brightens under the pointer and dips
## a little when pressed, springing back on release. Works the same with a finger.
static func feedback(button: BaseButton) -> void:
	if button.has_meta(&"ui_feedback"):
		return
	button.set_meta(&"ui_feedback", true)
	button.resized.connect(func() -> void: button.pivot_offset = button.size * 0.5)
	button.mouse_entered.connect(func() -> void: _glow(button, not button.disabled))
	button.mouse_exited.connect(func() -> void: _glow(button, false))
	button.button_down.connect(func() -> void: _squeeze(button, true))
	button.button_up.connect(func() -> void: _squeeze(button, false))


static func _glow(button: BaseButton, on: bool) -> void:
	var motion := button.create_tween()
	motion.tween_property(button, "self_modulate", HOVER_GLOW if on else Color.WHITE, 0.12 if on else 0.22)


static func _squeeze(button: BaseButton, down: bool) -> void:
	if not button.is_inside_tree():
		return
	button.pivot_offset = button.size * 0.5
	var motion := button.create_tween()
	if down:
		motion.tween_property(button, "scale", Vector2.ONE * PRESS_SCALE, 0.05)
	else:
		motion.tween_property(button, "scale", Vector2.ONE, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


static func select(button: Button, skin: String, accent: Color = GREEN) -> void:
	set_button_normal_style(button, box(skin + "_selected", 8, 8))
	if skin == "queue_row":
		return
	emphasis(button, accent, false)
	var underline := ColorRect.new()
	underline.name = "SelectionUnderline"
	underline.color = accent
	underline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(underline)
	underline.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	underline.offset_left = 4
	underline.offset_right = -4
	underline.offset_top = -3
	underline.offset_bottom = -1


static func set_button_normal_style(button: Button, style: StyleBox = null) -> void:
	var padding: float = button.get_meta(BADGE_INSET, 0.0)
	var styles: Dictionary = button.get_meta(&"badge_styles", {})
	if padding > 0.0:
		button.remove_theme_stylebox_override("normal")
		styles["normal"] = style
		button.set_meta(&"badge_styles", styles)
		var source := style if style != null else button.get_theme_stylebox("normal")
		_apply_button_inset(button, "normal", source, padding)
	elif style == null:
		button.remove_theme_stylebox_override("normal")
	else:
		button.add_theme_stylebox_override("normal", style)


static func set_button_badge_inset(button: BaseButton, padding: float) -> void:
	var previous: float = button.get_meta(BADGE_INSET, 0.0)
	if is_equal_approx(padding, previous):
		return
	button.set_meta(BADGE_INSET, padding)
	var styles: Dictionary = button.get_meta(&"badge_styles", {})
	for state in BUTTON_STYLES:
		if previous == 0.0:
			styles[state] = button.get_theme_stylebox(state) if button.has_theme_stylebox_override(state) else null
		button.remove_theme_stylebox_override(state)
		var original := styles[state] as StyleBox
		if padding > 0.0:
			_apply_button_inset(button, state, original if original != null else button.get_theme_stylebox(state), padding)
		elif original != null:
			button.add_theme_stylebox_override(state, original)
	button.set_meta(&"badge_styles", styles if padding > 0.0 else {})


static func _apply_button_inset(button: BaseButton, state: String, source: StyleBox, padding: float) -> void:
	var padded := source.duplicate() as StyleBox
	padded.content_margin_right = maxf(padded.get_margin(SIDE_RIGHT), padding)
	button.add_theme_stylebox_override(state, padded)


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
	var result: Button = TouchButton.new() if TouchUI.active() else Button.new()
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
	feedback(result)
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
