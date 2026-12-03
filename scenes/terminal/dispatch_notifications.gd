class_name DispatchNotifications
extends Control

signal opened(app: String, target: String)
signal updated
## A new message arrived. soft = it landed in the chat the player is reading (no badge, quieter sound).
## app/target/title tell the desktop which event sound to play.
signal chime(soft: bool, app: String, target: String, title: String)
signal center_visibility_changed

const WORK_COLOR := Color("#f3d276")
const PERSONAL_COLOR := Color("#8fc2fa")
const BADGE_WIDTH := 24
const BADGE_HEIGHT := 18
const BADGE_EDGE := 6
const BADGE_GAP := 3
const TOAST_WIDTH := 308.0
const CENTER_WIDTH := 344.0
const CENTER_HEIGHT := 356.0
const CHIME_INTERVAL_MS := 450
## Badge target that counts every topic of an app, personal messages included.
const ALL_TOPICS := "*"

var unread: Dictionary[String, Dictionary] = {}
var _badges: Dictionary = {}
var _previews: Array[Dictionary] = []
var _next_chime_at := 0
var _last_chime_key := ""
var _pending_chime: Array = []
var _chime_timer: Timer
var _center_button: Button
var _center: PanelContainer
var _notice_list: VBoxContainer
var _clear_button: Button
var _work_counter: Label
var _center_dirty := false
var _call_toast: PanelContainer
var _call_heading: Label
var _caller: Label
var answer_button: Button
var _decline_button: Button
var _connected_call_width := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 17
	_chime_timer = Timer.new()
	_chime_timer.one_shot = true
	_chime_timer.timeout.connect(_flush_pending_chime)
	add_child(_chime_timer)
	_build_center()
	_call_toast = TerminalUI.panel(self, "dialog", 8, 10)
	_call_toast.custom_minimum_size.x = TOAST_WIDTH
	var call_plate := _notice_plate(WORK_COLOR)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		call_plate.set_content_margin(side, 10)
	_call_toast.add_theme_stylebox_override("panel", call_plate)
	var call_body := TerminalUI.column(_call_toast, 4)
	_call_heading = TerminalUI.label(call_body, L10n.t("Входящий звонок"), 13, true)
	_call_heading.add_theme_color_override("font_color", WORK_COLOR)
	_caller = TerminalUI.label(call_body, "", 18, true)
	_caller.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var actions := TerminalUI.row(call_body, 8)
	answer_button = TerminalUI.button(actions, L10n.t("Ответить"), Callable(), "", "phone", 32)
	TerminalUI.emphasis(answer_button, WORK_COLOR)
	_decline_button = TerminalUI.button(actions, L10n.t("Отклонить"), Callable(), "", "", 32)
	_call_toast.hide()
	_call_toast.minimum_size_changed.connect(_layout_overlays, CONNECT_DEFERRED)
	resized.connect(_layout_overlays)
	_layout_overlays()


func _build_center() -> void:
	_center_button = TerminalUI.button(self, "", _toggle_center, "", "", 32)
	_center_button.custom_minimum_size.x = 204
	_center_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var content := TerminalUI.row(TerminalUI.button_content(_center_button, L10n.t("Уведомления")), 5)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	TerminalUI.label(content, L10n.t("Уведомления"), 14, true).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_work_counter = _make_counter(content, WORK_COLOR)

	_center = TerminalUI.panel(self, "dialog", 8, 9)
	var layout := TerminalUI.column(_center, 7)
	var header := TerminalUI.row(layout, 7)
	TerminalUI.label(header, L10n.t("Уведомления"), 17, true).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var close := TerminalUI.button(header, "×", close_center.bind(true), "", "", 27)
	close.custom_minimum_size.x = 30
	close.tooltip_text = L10n.t("Закрыть уведомления")
	close.accessibility_name = close.tooltip_text
	_notice_list = TerminalUI.scrolling(layout)
	var actions := TerminalUI.row(layout)
	actions.alignment = BoxContainer.ALIGNMENT_END
	_clear_button = TerminalUI.button(actions, L10n.t("Отметить все прочитанными"), _mark_all_read, "", "", 28)
	_center.hide()
	_refresh_counters()


func bind_calls(answer: Callable, decline: Callable) -> void:
	answer_button.pressed.connect(answer)
	_decline_button.pressed.connect(decline)


func incoming_call(party: String = "", waiting: bool = false) -> void:
	_call_toast.visible = not party.is_empty()
	_call_heading.text = L10n.t("Абонент ждёт ответа") if waiting else L10n.t("Входящий звонок")
	_caller.text = party
	_layout_overlays()


func call_panel_open(width: float = 0.0) -> void:
	_connected_call_width = width
	_layout_overlays()


func dock_button(holder: Container = null) -> void:
	var parent: Control = self if holder == null else holder
	if _center_button.get_parent() != parent:
		_center_button.reparent(parent, false)
	_layout_overlays()


func set_button_visible(available: bool) -> void:
	_center_button.visible = available


func _layout_overlays() -> void:
	if _center_button.get_parent() == self:
		TerminalUI.place(_center_button, maxf(10.0, size.x - 226.0), 28.0, 204.0, 32.0)
	_call_toast.position = Vector2(maxf(10.0, size.x - TOAST_WIDTH - 22.0), 66.0)
	_call_toast.size.x = TOAST_WIDTH
	var top := _call_toast.position.y + _call_toast.get_combined_minimum_size().y + 8.0 if _call_toast.visible else 66.0
	var width := minf(CENTER_WIDTH, size.x - 24.0)
	var right := 22.0
	if _connected_call_width > 0.0:
		right += _connected_call_width + 8.0
	TerminalUI.place(_center, maxf(12.0, size.x - width - right), top, width,
		minf(CENTER_HEIGHT, maxf(108.0, size.y - top - 72.0)))


func center_is_open() -> bool:
	return _center.visible


func close_center(restore_focus: bool = false) -> void:
	if not _center.visible:
		return
	_center.hide()
	if restore_focus:
		_center_button.grab_focus()
	center_visibility_changed.emit()


func _toggle_center() -> void:
	if center_is_open():
		close_center(true)
		return
	_render_center()
	_center.show()
	center_visibility_changed.emit()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not center_is_open():
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var point: Vector2 = get_canvas_transform().affine_inverse() * event.position
		if not _center.get_global_rect().has_point(point) and not _center_button.get_global_rect().has_point(point):
			close_center()


func snapshot_previews() -> Array[Dictionary]:
	return _previews.duplicate(true)


func restore(topics: Dictionary, previews: Variant) -> void:
	unread.assign(topics)
	_previews.clear()
	if previews is Array:
		for entry in previews:
			if entry is Dictionary and entry.get("app") is String and entry.get("target") is String \
					and unread.get(entry.app, {}).has(entry.target) and entry.get("title") is String and entry.get("detail") is String:
				_previews.append(entry)
	for app in unread:
		for target: String in unread[app]:
			if not _previews.any(func(entry: Dictionary) -> bool: return entry.app == app and entry.target == target):
				_previews.append({"app": app, "target": target, "title": L10n.t("Непрочитанные сообщения"), "detail": ""})
	_refresh_badges()
	_refresh_counters()


func post(app: String, target: String, title: String, detail: String, already_open: bool = false) -> void:
	if already_open:
		_ring(true, app, target, title)
		return
	if not unread.has(app):
		unread[app] = {}
	unread[app][target] = int(unread[app].get(target, 0)) + 1
	_previews = _previews.filter(func(entry: Dictionary) -> bool: return entry.app != app or entry.target != target)
	_previews.push_front({"app": app, "target": target, "title": title, "detail": detail})
	_ring(false, app, target, title)
	_refresh_unread()


## One chime per CHIME_INTERVAL_MS so rapid bursts from the same thread do not rattle;
## a chime from a different app/target within the cooldown is queued briefly instead of dropped.
func _ring(soft: bool, app: String, target: String, title: String) -> void:
	var now := Time.get_ticks_msec()
	var key := app + "|" + target
	if now >= _next_chime_at:
		_next_chime_at = now + CHIME_INTERVAL_MS
		_last_chime_key = key
		_pending_chime.clear()
		if is_instance_valid(_chime_timer):
			_chime_timer.stop()
		chime.emit(soft, app, target, title)
	elif key != _last_chime_key and is_inside_tree() and is_instance_valid(_chime_timer):
		_pending_chime = [soft, app, target, title]
		if _chime_timer.is_stopped():
			_chime_timer.start(maxf(0.05, float(_next_chime_at - now) / 1000.0))


func _flush_pending_chime() -> void:
	if _pending_chime.is_empty():
		return
	var queued := _pending_chime
	_pending_chime = []
	_next_chime_at = Time.get_ticks_msec() + CHIME_INTERVAL_MS
	_last_chime_key = str(queued[1]) + "|" + str(queued[2])
	chime.emit(queued[0], queued[1], queued[2], queued[3])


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
	_previews = _previews.filter(func(entry: Dictionary) -> bool:
		return entry.app != app or (not target.is_empty() and entry.target != target))
	_refresh_unread()


func _mark_all_read() -> void:
	unread.clear()
	_previews.clear()
	_refresh_unread()


func _refresh_unread() -> void:
	_refresh_badges()
	_refresh_counters()
	if center_is_open() and not _center_dirty:
		_center_dirty = true
		_render_center_if_open.call_deferred()
	updated.emit()


func _refresh_counters() -> void:
	var work := 0
	var personal := 0
	for app in unread.keys():
		var topics: Dictionary = unread[app]
		for target: String in topics.keys():
			var count := int(topics[target])
			if count <= 0:
				topics.erase(target)
				continue
			if app == "Dispatch" and target == PersonalInbox.TARGET:
				personal += count
			else:
				work += count
		if topics.is_empty():
			unread.erase(app)
	_set_count(_work_counter, work + personal, 99)
	_center_button.tooltip_text = L10n.t("Уведомления · Непрочитанных: %d") % (work + personal)
	_center_button.accessibility_name = _center_button.tooltip_text


func _render_center_if_open() -> void:
	_center_dirty = false
	if center_is_open():
		_render_center()


func _render_center() -> void:
	var scroll := _notice_list.get_parent() as ScrollContainer
	var scroll_position := scroll.scroll_vertical
	TerminalUI.clear(_notice_list)
	_clear_button.disabled = _previews.is_empty()
	for entry in _previews:
		var accent := _notification_color(entry.app, entry.target)
		var item := TerminalUI.button(_notice_list, "", _open_entry.bind(entry.app, entry.target), "", "", 56)
		item.clip_contents = true
		var caption := "%s. %s. %s" % [tr(entry.app), entry.title, entry.detail]
		var padding := TerminalUI.button_content(item, caption)
		var content := TerminalUI.column(padding, 2)
		content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var header := TerminalUI.row(content, 8)
		header.mouse_filter = Control.MOUSE_FILTER_IGNORE
		TerminalUI.label(header, tr(entry.app), 12, true).add_theme_color_override("font_color", accent)
		var counter := _make_counter(header, accent)
		_set_count(counter, int(unread[entry.app][entry.target]), 99)
		TerminalUI.wrapped(content, L10n.t(entry.title), 14, true)
		if not entry.detail.is_empty():
			TerminalUI.wrapped(content, entry.detail, 12)
		padding.minimum_size_changed.connect(func() -> void:
			if item.is_inside_tree():
				item.custom_minimum_size.y = maxf(56.0, padding.get_combined_minimum_size().y), CONNECT_DEFERRED)
		for state in ["normal", "hover", "pressed"]:
			item.add_theme_stylebox_override(state, _notice_plate(accent, state == "hover"))
	if _previews.is_empty():
		TerminalUI.muted(_notice_list, L10n.t("Нет непрочитанных уведомлений."))
	scroll.set_deferred("scroll_vertical", scroll_position)


func _open_entry(app: String, target: String) -> void:
	close_center()
	opened.emit(app, target)


func add_badge(button: BaseButton, app: String, target: String = "", include_personal: bool = true, compact: bool = false) -> void:
	var counters := HBoxContainer.new()
	var edge := 3 if compact else BADGE_EDGE
	counters.alignment = BoxContainer.ALIGNMENT_END
	counters.mouse_filter = Control.MOUSE_FILTER_IGNORE
	counters.add_theme_constant_override("separation", BADGE_GAP)
	button.add_child(counters)
	# One counter per button: Dispatch's launcher and task tiles count personal messages too.
	_add_counter(counters, app, ALL_TOPICS if include_personal and app == "Dispatch" and target.is_empty() else target)
	button.resized.connect(_position_badges.bind(button, counters, edge))
	var layout := _layout_badges.bind(weakref(button), weakref(counters), edge)
	counters.minimum_size_changed.connect(layout, CONNECT_DEFERRED)
	for badge: Label in counters.get_children():
		badge.visibility_changed.connect(layout, CONNECT_DEFERRED)
	layout.call()


## Compact taskbar tiles: small counters pinned over the top-right corner, so the icon stays centred.
func add_corner_badge(button: BaseButton, app: String) -> void:
	var counters := VBoxContainer.new()
	counters.mouse_filter = Control.MOUSE_FILTER_IGNORE
	counters.add_theme_constant_override("separation", 1)
	button.add_child(counters)
	_add_counter(counters, app, ALL_TOPICS if app == "Dispatch" else "")
	for badge: Label in counters.get_children():
		badge.custom_minimum_size = Vector2(15, 12)
		badge.add_theme_font_size_override("font_size", 9)
		var style := badge.get_theme_stylebox("normal").duplicate() as StyleBoxFlat
		style.content_margin_left = 1
		style.content_margin_right = 1
		style.content_margin_top = 0
		style.content_margin_bottom = 0
		badge.add_theme_stylebox_override("normal", style)
	# Weak references: a deferred call may run after the taskbar rebuilt and freed both nodes.
	var place := _place_corner_badge.bind(weakref(button), weakref(counters))
	button.resized.connect(place)
	counters.minimum_size_changed.connect(place, CONNECT_DEFERRED)
	for badge: Label in counters.get_children():
		badge.visibility_changed.connect(place, CONNECT_DEFERRED)
	place.call_deferred()


func _place_corner_badge(button_ref: WeakRef, counters_ref: WeakRef) -> void:
	var button := button_ref.get_ref() as BaseButton
	var counters := counters_ref.get_ref() as VBoxContainer
	if button == null or counters == null:
		return
	counters.size = counters.get_minimum_size()
	counters.position = Vector2(button.size.x - counters.size.x, 0.0)


func _position_badges(button: BaseButton, counters: HBoxContainer, edge: int) -> void:
	var span := counters.get_minimum_size()
	counters.size = span
	counters.position = Vector2(button.size.x - edge - span.x, floorf((button.size.y - span.y) * 0.5))


func _layout_badges(button_ref: WeakRef, counters_ref: WeakRef, edge: int) -> void:
	var button := button_ref.get_ref() as BaseButton
	var counters := counters_ref.get_ref() as HBoxContainer
	if button == null or counters == null or not counters.is_inside_tree():
		return
	var width := counters.get_minimum_size().x
	TerminalUI.set_button_badge_inset(button, width + edge + BADGE_GAP if width > 0 else 0.0)
	_position_badges(button, counters, edge)


func add_inline_badge(parent: HBoxContainer, app: String, target: String) -> void:
	_add_counter(parent, app, target)


func _add_counter(parent: BoxContainer, app: String, target: String) -> void:
	var badge := _make_counter(parent, _notification_color(app, target))
	_badges[badge] = [app, target]
	badge.tree_exiting.connect(func() -> void: _badges.erase(badge))
	_set_badge(badge, app, target)


func _make_counter(parent: BoxContainer, accent: Color) -> Label:
	var badge := Label.new()
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.custom_minimum_size = Vector2(BADGE_WIDTH, BADGE_HEIGHT)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.add_theme_font_override("font", TerminalUI.BOLD)
	badge.add_theme_font_size_override("font_size", 11)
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
	return badge


func _refresh_badges() -> void:
	for badge: Label in _badges:
		var key: Array = _badges[badge]
		_set_badge(badge, key[0], key[1])


func _set_badge(badge: Label, app: String, target: String) -> void:
	var count := 0
	var topics: Dictionary = unread.get(app, {})
	if target == ALL_TOPICS:
		for topic: String in topics:
			count += int(topics[topic])
	elif target.is_empty():
		for topic: String in topics:
			if app != "Dispatch" or topic != PersonalInbox.TARGET:
				count += int(topics[topic])
	else:
		count = topics.get(target, 0)
	_set_count(badge, count, 9)


func _set_count(badge: Label, count: int, limit: int) -> void:
	badge.visible = count > 0
	badge.text = str(count) if count <= limit else "%d+" % limit


func _notification_color(app: String, target: String) -> Color:
	return PERSONAL_COLOR if app == "Dispatch" and target == PersonalInbox.TARGET else WORK_COLOR


func _notice_plate(accent: Color, hovered: bool = false) -> StyleBoxFlat:
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color("#10171a").lerp(accent, 0.14 if hovered else 0.07)
	plate.border_color = accent if hovered else accent.darkened(0.22)
	plate.set_border_width_all(1)
	plate.shadow_color = Color(0, 0, 0, 0.42)
	plate.shadow_size = 4
	return plate
