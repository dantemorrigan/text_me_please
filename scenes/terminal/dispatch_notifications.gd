class_name DispatchNotifications
extends Control

signal opened(app: String, target: String)
signal updated
signal chime

const WORK_COLOR := Color("#f3d276")
const PERSONAL_COLOR := Color("#8fc2fa")
const TOAST_WIDTH := 308.0
const TOAST_MIN_HEIGHT := 102.0
const TOAST_PADDING_Y := 8.0

var unread: Dictionary[String, Dictionary] = {}
var _badges: Dictionary = {}
var _queue: Array[Dictionary] = []
var _current: Dictionary = {}
var _toast: Button
var _toast_content: HBoxContainer
var _app: Label
var _title: Label
var _detail: Label
var _accent: ColorRect
var _icon: TextureRect
var _timeout: Timer
var _motion: Tween
var _call_toast: PanelContainer
var _caller: Label
var answer_button: Button
var _decline_button: Button
var _call_panel_open := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 17
	_toast = Button.new()
	_toast.custom_minimum_size = Vector2(TOAST_WIDTH, TOAST_MIN_HEIGHT)
	_toast.size = _toast.custom_minimum_size
	_toast.focus_mode = Control.FOCUS_NONE
	_toast.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_toast.pressed.connect(_open)
	add_child(_toast)
	_toast.hide()

	var inner := TerminalUI.row(_toast, 9)
	_toast_content = inner
	inner.minimum_size_changed.connect(_fit_message_toast, CONNECT_DEFERRED)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inner.offset_left = 9
	inner.offset_top = TOAST_PADDING_Y
	inner.offset_right = -10
	inner.offset_bottom = -TOAST_PADDING_Y
	_accent = ColorRect.new()
	_accent.custom_minimum_size.x = 3
	_accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(_accent)
	_icon = TextureRect.new()
	_icon.custom_minimum_size.x = 22
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_icon.custom_minimum_size.y = 22
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(_icon)
	var text := TerminalUI.column(inner, 2)
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_app = TerminalUI.label(text, "", 12, true)
	_title = TerminalUI.label(text, "", 16, true)
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_detail = TerminalUI.wrapped(text, "", 13)
	_detail.max_lines_visible = 2
	_detail.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

	_timeout = Timer.new()
	_timeout.one_shot = true
	add_child(_timeout)
	_timeout.timeout.connect(_show_next)
	_call_toast = TerminalUI.panel(self, "dialog", 8, 10)
	_call_toast.custom_minimum_size.x = TOAST_WIDTH
	var call_plate := _notice_plate(WORK_COLOR)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		call_plate.set_content_margin(side, 10)
	_call_toast.add_theme_stylebox_override("panel", call_plate)
	var call_body := TerminalUI.column(_call_toast, 4)
	var heading := TerminalUI.label(call_body, "Входящий звонок", 13, true)
	heading.add_theme_color_override("font_color", WORK_COLOR)
	_caller = TerminalUI.label(call_body, "", 18, true)
	_caller.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var actions := TerminalUI.row(call_body, 8)
	answer_button = TerminalUI.button(actions, "Ответить", Callable(), "", "phone", 32)
	TerminalUI.emphasis(answer_button, WORK_COLOR)
	_decline_button = TerminalUI.button(actions, "Отклонить", Callable(), "", "", 32)
	_call_toast.hide()


func bind_calls(answer: Callable, decline: Callable) -> void:
	answer_button.pressed.connect(answer)
	_decline_button.pressed.connect(decline)


func incoming_call(party: String = "") -> void:
	_call_toast.visible = not party.is_empty()
	_caller.text = party
	_call_toast.position = Vector2(size.x - TOAST_WIDTH - 22, 63)
	_call_toast.size.x = TOAST_WIDTH
	_toast.position.y = _message_toast_y()


func _message_toast_y() -> float:
	if _call_toast.visible:
		return 174.0
	return size.y - _toast.size.y - 77.0 if _call_panel_open else 63.0


func _fit_message_toast() -> void:
	var height := _toast_content.get_combined_minimum_size().y + 2.0 * TOAST_PADDING_Y
	_toast.size.y = maxf(TOAST_MIN_HEIGHT, height)
	_toast.position.y = _message_toast_y()


func call_panel_open(active: bool) -> void:
	_call_panel_open = active
	_toast.position.y = _message_toast_y()


func dismiss_toasts() -> void:
	_timeout.stop()
	if _motion != null:
		_motion.kill()
	_queue.clear()
	_current.clear()
	_toast.hide()


func post(app: String, target: String, title: String, detail: String, icon: Texture2D, already_open: bool = false) -> void:
	if already_open:
		return
	if not unread.has(app):
		unread[app] = {}
	unread[app][target] = int(unread[app].get(target, 0)) + 1
	var notice := {"app": app, "target": target, "title": title, "detail": detail, "icon": icon}
	if _same_target(_current, app, target):
		_current = notice
		_render()
		_timeout.start(4.8)
	else:
		_queue = _queue.filter(func(item: Dictionary) -> bool: return not _same_target(item, app, target))
		_queue.append(notice)
		if _queue.size() > 5:
			_queue.pop_front()
		if _current.is_empty():
			_show_next()
	_refresh_badges()
	updated.emit()


func mark_read(app: String, target: String = "") -> void:
	if not unread.has(app):
		return
	if target.is_empty():
		unread.erase(app)
	elif unread[app].erase(target):
		if unread[app].is_empty():
			unread.erase(app)
	else:
		return
	_queue = _queue.filter(func(item: Dictionary) -> bool: return not _same_target(item, app, target))
	if _same_target(_current, app, target):
		_show_next()
	_refresh_badges()
	updated.emit()


func add_badge(button: BaseButton, app: String, target: String = "", include_personal: bool = true) -> void:
	var counters := HBoxContainer.new()
	counters.alignment = BoxContainer.ALIGNMENT_END
	counters.mouse_filter = Control.MOUSE_FILTER_IGNORE
	counters.add_theme_constant_override("separation", 3)
	button.add_child(counters)
	counters.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	counters.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	counters.offset_left = -2
	counters.offset_right = -2
	counters.offset_top = -4
	counters.offset_bottom = 12
	_add_counter(counters, app, target)
	if include_personal and app == "Dispatch" and target.is_empty():
		_add_counter(counters, app, PersonalInbox.TARGET)


func _add_counter(parent: HBoxContainer, app: String, target: String) -> void:
	var badge := Label.new()
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.custom_minimum_size = Vector2(17, 16)
	badge.add_theme_font_override("font", TerminalUI.BOLD)
	badge.add_theme_font_size_override("font_size", 11)
	var accent := _notification_color(app, target)
	badge.add_theme_color_override("font_color", accent)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#15201e").lerp(accent, 0.10)
	style.border_color = accent
	style.set_border_width_all(1)
	style.set_corner_radius_all(3)
	style.content_margin_left = 3
	style.content_margin_right = 3
	badge.add_theme_stylebox_override("normal", style)
	parent.add_child(badge)
	_badges[badge] = [app, target]
	badge.tree_exiting.connect(func() -> void: _badges.erase(badge))
	_set_badge(badge, app, target)


func _refresh_badges() -> void:
	for badge: Label in _badges:
		var key: Array = _badges[badge]
		_set_badge(badge, key[0], key[1])


func _set_badge(badge: Label, app: String, target: String) -> void:
	var count := 0
	var topics: Dictionary = unread.get(app, {})
	if target.is_empty():
		for topic: String in topics:
			if app != "Dispatch" or topic != PersonalInbox.TARGET:
				count += int(topics[topic])
	else:
		count = topics.get(target, 0)
	badge.visible = count > 0
	badge.text = str(count) if count < 10 else "9+"


func _notification_color(app: String, target: String) -> Color:
	return PERSONAL_COLOR if app == "Dispatch" and target == PersonalInbox.TARGET else WORK_COLOR


func _same_target(item: Dictionary, app: String, target: String) -> bool:
	return item.get("app", "") == app and (target.is_empty() or item.target == target)


func _show_next() -> void:
	_timeout.stop()
	if _motion != null:
		_motion.kill()
	if _queue.is_empty():
		_current = {}
		_motion = create_tween()
		_motion.tween_property(_toast, "modulate:a", 0.0, 0.16)
		_motion.tween_callback(_toast.hide)
		return
	_current = _queue.pop_front()
	_render()
	_toast.modulate.a = 0.0
	_toast.position = Vector2(size.x - TOAST_WIDTH - 7, _message_toast_y())
	_toast.show()
	_motion = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_motion.tween_property(_toast, "modulate:a", 1.0, 0.22)
	_motion.tween_property(_toast, "position:x", size.x - TOAST_WIDTH - 22, 0.22)
	_timeout.start(4.8)
	chime.emit()


func _render() -> void:
	var accent := _notification_color(_current.app, _current.target)
	_app.text = tr(_current.app)
	_app.add_theme_color_override("font_color", accent)
	_title.text = _current.title
	var full_detail: bool = _current.app == "Запасы"
	_detail.max_lines_visible = -1 if full_detail else 2
	_detail.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING if full_detail else TextServer.OVERRUN_TRIM_ELLIPSIS
	_detail.text = _current.detail.replace("\n", " ")
	_fit_message_toast.call_deferred()
	_accent.color = accent
	_icon.texture = _current.icon
	_icon.modulate = accent
	_toast.accessibility_name = "%s. %s. %s" % [_app.text, _title.text, _detail.text]
	_toast.tooltip_text = "Открыть уведомление"
	for state in ["normal", "hover", "pressed"]:
		_toast.add_theme_stylebox_override(state, _notice_plate(accent, state == "hover"))


func _notice_plate(accent: Color, hovered: bool = false) -> StyleBoxFlat:
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color("#10171a").lerp(accent, 0.14 if hovered else 0.07)
	plate.border_color = accent if hovered else accent.darkened(0.22)
	plate.set_border_width_all(1)
	plate.shadow_color = Color(0, 0, 0, 0.42)
	plate.shadow_size = 4
	return plate


func _open() -> void:
	if not _current.is_empty():
		opened.emit(_current.app, _current.target)
