class_name DispatchDesktop
extends Control

signal return_to_title
signal shutdown_finished
signal wallpaper_changed(id: String)

const APP_ICONS := {
	"Dispatch": "chat", "Crews": "crew", "Directory": "address",
	"Shift Log": "log", "Police Line": "police", "Cameras": "camera", "Shop": "shop", "End of Shift": "check",
}
const SOUND_PATH := "res://assets/audio/dispatch/"
const CLICK := preload("res://assets/audio/sfx/mouse_click.wav")
const GAME_MINUTE_SECONDS := 10.0
const DESKTOP_MARGIN := 18.0
const TASKBAR_HEIGHT := 50.0
const CLOCK_WIDTH := 171.0
const DEFAULT_WALLPAPER := "fallsboro_dusk"
const WALLPAPER_DIR := "res://assets/terminal/wallpapers/"
const WALLPAPERS := {
	"fallsboro_dusk": ["Fallsboro at Dusk", "01_fallsboro_dusk.png"],
	"misty_lake": ["Misty Lake", "02_misty_lake.png"],
	"ridge_at_dusk": ["Mountains at Sunset", "03_ridge_at_dusk.png"],
	"october_aspen": ["October Aspen", "04_october_aspen.png"],
	"cat_at_the_window": ["Cat at the Window", "05_cat_at_the_window.png"],
	"winter_chickadee": ["Bird on a Snowy Branch", "06_winter_chickadee.png"],
	"lit_windows": ["Two Lit Windows", "07_lit_windows.png"],
	"old_steel_bridge": ["Old Steel Bridge", "08_old_steel_bridge.png"],
	"teal_steps": ["Teal Steps", "09_teal_steps.png"],
	"pixel_moon": ["Pixel Moon", "10_pixel_moon.png"],
	"classic": ["Classic Desktop", ""],
}

var session := DispatchSession.new()
var shop_account: ShopAccount
var surveillance := SurveillanceSystem.new()
var apps := DispatchApps.new(session)
var active_app := ""
var wallpaper_id := DEFAULT_WALLPAPER
var opened: Array[String] = []
var visible_apps: Array[String] = []
var modal_kind := ""
var shutting_down := false

var screen_content: Control
var wallpaper: TextureRect
var base: Control
var launcher: VBoxContainer
var window: PanelContainer
var window_title: Label
var window_icon: TextureRect
var page: MarginContainer
var camera_view: CameraMonitor
var shop_view: ShopWindow
var shop_tab := "supplies"
var shop_selected_order := 0
var shop_confirm: Button
var shop_confirmation_error: Label
var main_button: Button
var task_buttons: HBoxContainer
var call_button: Button
var clock: Label
var line_status: Label
var main_popup: PanelContainer
var handoff_button: Button
var modal: ColorRect
var modal_body: VBoxContainer
var modal_buttons: HBoxContainer
var previous_focus: Control
var effects: AudioStreamPlayer
var ui_click: AudioStreamPlayer
var phone: AudioStreamPlayer
var wind: AudioStreamPlayer
var keyboard: AudioStreamPlayer
var clock_timer: Timer
var last_call_status := ""
var _typing_variant := 0


func _ready() -> void:
	theme = TerminalUI.make_theme()
	clip_contents = true
	var black := ColorRect.new()
	black.color = Color("#050908")
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(black)
	screen_content = Control.new()
	screen_content.size = size
	screen_content.pivot_offset = size * 0.5
	add_child(screen_content)
	_build_wallpaper()
	base = Control.new()
	base.size = size
	screen_content.add_child(base)
	_build_launcher()
	_build_window()
	_build_taskbar()
	_build_system_menu()
	_build_audio()
	clock_timer = Timer.new()
	clock_timer.wait_time = GAME_MINUTE_SECONDS
	add_child(clock_timer)
	clock_timer.timeout.connect(session.advance_minutes.bind(1))
	clock_timer.start()
	if shop_account == null:
		shop_account = ShopAccount.new()
		shop_account.start_shift()
	session.clock_changed.connect(_update_clock)
	session.clock_changed.connect(_update_shop)
	session.shift_ended.connect(shop_account.finish_shift)
	session.changed.connect(_refresh_page)
	session.shift_ended.connect(_show_handoff)
	session.message_received.connect(_play_cue.bind("chat_incoming"))
	session.call_changed.connect(_call_changed)
	apps.open_application.connect(open_app)
	apps.request_modal.connect(_open_dialog)
	apps.rendered.connect(_connect_page_audio)
	surveillance.door_actuated.connect(_on_door_actuated)
	_update_clock()
	open_app("Dispatch")


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if shutting_down:
		get_viewport().set_input_as_handled()
		return
	if active_app == "Cameras" and not is_instance_valid(modal) and not main_popup.visible:
		if event is InputEventKey and event.pressed and not event.echo:
			var index := int(event.keycode) - int(KEY_1)
			if index >= 0 and index < SurveillanceSystem.CHANNELS.size():
				surveillance.select(index)
				get_viewport().set_input_as_handled()
				return
	if event.is_action_pressed("ui_cancel"):
		if is_instance_valid(modal):
			_close_dialog()
		elif main_popup.visible:
			_toggle_main()
		else:
			return
		get_viewport().set_input_as_handled()


func open_app(app_name: String) -> void:
	if not APP_ICONS.has(app_name) or shutting_down:
		return
	main_popup.hide()
	if app_name not in opened:
		opened.append(app_name)
	visible_apps.erase(app_name)
	visible_apps.append(app_name)
	_activate_app(app_name)


func minimize_app() -> void:
	visible_apps.erase(active_app)
	_activate_app(visible_apps.back() if not visible_apps.is_empty() else "")


func close_app() -> void:
	opened.erase(active_app)
	minimize_app()


func _activate_app(app_name: String) -> void:
	active_app = app_name
	window.visible = not active_app.is_empty()
	launcher.visible = not window.visible
	if window.visible:
		window_title.text = tr(active_app)
		window_icon.texture = TerminalUI.icon(APP_ICONS[active_app])
	_refresh_page()
	_refresh_taskbar(true)


func _refresh_page() -> void:
	if active_app != "Cameras" and is_instance_valid(camera_view):
		page.remove_child(camera_view)
		camera_view.queue_free()
		camera_view = null
	if active_app != "Shop" and is_instance_valid(shop_view):
		shop_tab = shop_view.tab
		shop_selected_order = shop_view.selected_order
		page.remove_child(shop_view)
		shop_view.queue_free()
		shop_view = null
	match active_app:
		"Cameras":
			if not is_instance_valid(camera_view):
				TerminalUI.clear(page)
				camera_view = CameraMonitor.new()
				camera_view.system = surveillance
				camera_view.session = session
				camera_view.shop_account = shop_account
				camera_view.restart_requested.connect(_restart_camera)
				camera_view.order_received.connect(_on_order_received)
				page.add_child(camera_view)
				_connect_page_audio(camera_view)
		"Shop":
			if not is_instance_valid(shop_view):
				TerminalUI.clear(page)
				shop_view = ShopWindow.new()
				shop_view.account = shop_account
				shop_view.session = session
				shop_view.tab = shop_tab
				shop_view.selected_order = shop_selected_order
				shop_view.selected_product = "camera" if shop_tab == "equipment" else "coffee"
				if shop_tab == "equipment":
					shop_view.target = "camera_01"
				shop_view.checkout_requested.connect(_open_dialog.bind("shop_checkout", {}))
				shop_view.cameras_requested.connect(_open_delivery_camera)
				shop_view.rendered.connect(_connect_page_audio.bind(shop_view))
				page.add_child(shop_view)
		"":
			pass
		_:
			apps.render(active_app, page)


func _update_shop() -> void:
	shop_account.update_deliveries(session.minute)
	if modal_kind == "shop_checkout" and is_instance_valid(shop_confirm):
		var problem := shop_account.checkout_problem(session.minute)
		shop_confirm.disabled = not problem.is_empty()
		shop_confirmation_error.text = problem


func _open_delivery_camera() -> void:
	surveillance.select(0)
	open_app("Cameras")


func _on_order_received() -> void:
	_play_cue("report_confirmed")


func _restart_camera(index: int) -> void:
	var generation := surveillance.begin_restart(index)
	if generation < 0:
		return
	_play_cue("crt_static_burst")
	await get_tree().create_timer(1.85).timeout
	if not shutting_down:
		surveillance.finish_restart(index, generation, true)


func _on_door_actuated(_door: StringName, _state: SurveillanceSystem.Door) -> void:
	effects.stream = preload("res://assets/audio/sfx/relay_tick.wav")
	effects.play()


func _build_wallpaper() -> void:
	if not WALLPAPERS.has(wallpaper_id):
		wallpaper_id = DEFAULT_WALLPAPER
	wallpaper = TextureRect.new()
	wallpaper.texture = _wallpaper_texture(wallpaper_id)
	wallpaper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wallpaper.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	wallpaper.size = size
	wallpaper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen_content.add_child(wallpaper)


func _wallpaper_texture(id: String) -> Texture2D:
	var filename: String = WALLPAPERS[id][1]
	if not filename.is_empty():
		return load(WALLPAPER_DIR + filename) as Texture2D
	var field := AtlasTexture.new()
	field.atlas = TerminalUI.image("desktop_field")
	field.region = Rect2(20, 20, 760, 560)
	field.filter_clip = true
	return field


func _build_launcher() -> void:
	var heading := TerminalUI.label(base, tr("FALLSBORO"), 24, true)
	TerminalUI.place(heading, 34, 23, 310, 33)
	var caption := TerminalUI.label(base, tr("Municipal Emergency Services"), 15)
	caption.modulate = TerminalUI.SOFT
	TerminalUI.place(caption, 35, 59, 400, 25)
	launcher = TerminalUI.column(base, 15)
	TerminalUI.place(launcher, 34, 108, 218, 325)
	for app: String in APP_ICONS:
		if app == "End of Shift":
			continue
		var shortcut := _button(launcher, tr(app), open_app.bind(app), "", APP_ICONS[app], 49, 24)
		shortcut.alignment = HORIZONTAL_ALIGNMENT_LEFT
		shortcut.add_theme_font_override("font", TerminalUI.BOLD)


func _build_window() -> void:
	window = TerminalUI.panel(base, "window", 8, 6)
	TerminalUI.place(window, DESKTOP_MARGIN, DESKTOP_MARGIN, size.x - 2 * DESKTOP_MARGIN,
		_taskbar_top() - DESKTOP_MARGIN - 6)
	window.clip_contents = true
	var layout := TerminalUI.column(window, 5)
	var title_bar := TerminalUI.panel(layout, "titlebar", 6, 3)
	var title_content := TerminalUI.row(title_bar, 5)
	window_icon = TextureRect.new()
	window_icon.custom_minimum_size = Vector2(19, 19)
	window_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	title_content.add_child(window_icon)
	window_title = TerminalUI.label(title_content, "", 17, true)
	window_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var minimize := _button(title_content, "", minimize_app, "MinimizeButton", "minimize", 34, 24)
	minimize.custom_minimum_size.x = 36
	minimize.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	minimize.tooltip_text = tr("Minimize")
	var close := _button(title_content, "", close_app, "CloseButton", "close", 34, 24)
	close.custom_minimum_size.x = 36
	close.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	close.tooltip_text = tr("Close window")
	page = MarginContainer.new()
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.clip_contents = true
	layout.add_child(page)
	var footer := TerminalUI.row(TerminalUI.panel(layout, "status_bar", 5, 3))
	var service := TerminalUI.label(footer, tr("Fallsboro Emergency Services"), 13)
	service.add_theme_font_override("font", TerminalUI.MONO)
	service.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line_status = TerminalUI.label(footer, tr("LINE 1 READY"), 13)
	line_status.add_theme_font_override("font", TerminalUI.MONO)


func _taskbar_top() -> float:
	return size.y - DESKTOP_MARGIN - TASKBAR_HEIGHT


func _build_taskbar() -> void:
	var top := _taskbar_top()
	var button_y := top + 8.0
	var clock_left := size.x - DESKTOP_MARGIN - 8.0 - CLOCK_WIDTH
	var call_left := clock_left - 34.0
	var bar := TerminalUI.panel(base, "taskbar", 8, 0)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	TerminalUI.place(bar, DESKTOP_MARGIN, top, size.x - 2 * DESKTOP_MARGIN, TASKBAR_HEIGHT)
	main_button = _button(base, tr("Main"), _toggle_main, "", "", 33)
	TerminalUI.place(main_button, DESKTOP_MARGIN + 8, button_y, 70, 33)
	task_buttons = TerminalUI.row(base, 4)
	var task_left := main_button.position.x + main_button.size.x + 7.0
	TerminalUI.place(task_buttons, task_left, button_y, call_left - task_left - 4.0, 33)
	call_button = _button(base, "", _open_dialog.bind("call", {}), "TaskButton", "phone", 33)
	call_button.tooltip_text = tr("Open call")
	TerminalUI.place(call_button, call_left, button_y, 29, 33)
	call_button.hide()
	var well := TerminalUI.panel(base, "clock_well", 6, 3)
	TerminalUI.place(well, clock_left, button_y, CLOCK_WIDTH, 33)
	clock = TerminalUI.label(well, "", 13)
	clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clock.add_theme_font_override("font", TerminalUI.MONO)


func _build_system_menu() -> void:
	main_popup = TerminalUI.panel(base, "system_menu", 8, 6)
	var items := TerminalUI.column(main_popup, 3)
	for app: String in APP_ICONS:
		if app != "End of Shift":
			var launch := _button(items, tr(app), open_app.bind(app), "", APP_ICONS[app])
			launch.alignment = HORIZONTAL_ALIGNMENT_LEFT
	handoff_button = _button(items, tr("End of Shift"), open_app.bind("End of Shift"), "", "check")
	handoff_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	handoff_button.hide()
	var wallpaper_button := _button(items, tr("Wallpaper…"), _open_dialog.bind("wallpaper", {}))
	wallpaper_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var title := _button(items, tr("Return to Title…"), _open_dialog.bind("title", {}))
	title.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var off := _button(items, tr("Shut Down…"), _open_dialog.bind("shutdown", {}), "", "power")
	off.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_position_system_menu(false)
	main_popup.hide()


func _refresh_taskbar(focus_active: bool = false) -> void:
	TerminalUI.clear(task_buttons)
	var focus: Control = main_button
	var available_width := task_buttons.size.x - 4.0 * maxi(0, opened.size() - 1)
	var preferred_widths: Array[float] = []
	var total_width := 0.0
	for app in opened:
		var font := TerminalUI.BOLD if app == active_app else TerminalUI.SANS
		var label_width := font.get_string_size(tr(app), HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		var width := maxf(72, ceilf(label_width) + 20.0)
		preferred_widths.append(width)
		total_width += width
	var width_scale := minf(1.0, available_width / maxf(1.0, total_width))
	for index in range(opened.size()):
		var app := opened[index]
		var task := _button(task_buttons, tr(app), open_app.bind(app), "TaskButton")
		task.custom_minimum_size.x = floorf(preferred_widths[index] * width_scale)
		task.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		task.tooltip_text = tr(app)
		if app == active_app:
			TerminalUI.select(task, "task_button")
			focus = task
	if focus_active and not is_instance_valid(modal):
		focus.grab_focus()


func _position_system_menu(with_handoff: bool) -> void:
	var height := 412.0 if with_handoff else 377.0
	TerminalUI.place(main_popup, main_button.position.x, _taskbar_top() - height - 4.0, 216, height)


func _show_handoff() -> void:
	handoff_button.show()
	_position_system_menu(true)
	open_app("End of Shift")


func _update_clock() -> void:
	clock.text = "%s  %s" % [DispatchSession.DATE, session.time_label()]
	_update_line_status()


func _update_line_status() -> void:
	if not session.call.is_empty():
		line_status.text = tr("LINE IN USE")
		line_status.add_theme_color_override("font_color", TerminalUI.AMBER)
	elif session.is_ended():
		line_status.text = tr("SHIFT ENDED")
		line_status.add_theme_color_override("font_color", TerminalUI.SOFT)
	else:
		line_status.text = tr("LINE 1 READY")
		line_status.add_theme_color_override("font_color", TerminalUI.GREEN)


func _toggle_main() -> void:
	main_popup.visible = not main_popup.visible
	if main_popup.visible:
		main_popup.get_child(0).get_child(0).grab_focus()
	else:
		main_button.grab_focus()


func _open_dialog(kind: String, context: Dictionary) -> void:
	if shutting_down or (kind == "call" and session.call.is_empty()):
		return
	var kept_focus := previous_focus if is_instance_valid(modal) else get_viewport().gui_get_focus_owner()
	_close_dialog(false)
	if main_popup.visible:
		main_popup.hide()
		kept_focus = main_button
	previous_focus = kept_focus
	modal_kind = kind
	base.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	modal = ColorRect.new()
	modal.color = Color(0.012, 0.023, 0.018, 0.76)
	modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(modal)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal.add_child(center)
	var panel := TerminalUI.panel(center, "dialog", 8, 12)
	panel.custom_minimum_size.x = 455
	var layout := TerminalUI.column(panel, 9)
	var heading := TerminalUI.panel(layout, "titlebar", 6, 5)
	var captions := {
		"shutdown": "Shut Down", "title": "Return to Title", "new_case": "New Case", "edit_case": "Edit Case",
		"verify": "Verify Address", "assign": "Send Crew", "report": "Police Report",
		"close_case": "Close Case", "call": "Telephone", "wallpaper": "Desktop Wallpaper",
		"shop_checkout": "Confirm Shop Order",
	}
	TerminalUI.label(heading, tr(captions[kind]), 17, true)
	modal_body = TerminalUI.column(layout, 6)
	modal_buttons = TerminalUI.row(layout, 8)
	modal_buttons.alignment = BoxContainer.ALIGNMENT_END
	match kind:
		"shutdown":
			TerminalUI.label(modal_body, tr("Shut down this computer?"), 19, true)
			TerminalUI.muted(modal_body, tr("The current shift will end."))
			TerminalUI.emphasis(_button(modal_buttons, tr("Shut Down"), _shutdown, "", "power"), TerminalUI.RED)
			_cancel_button().grab_focus()
		"title":
			TerminalUI.muted(modal_body, tr("Return to the title screen and end this shift?"))
			_button(modal_buttons, tr("Return to Title"), _return_title)
			_cancel_button().grab_focus()
		"new_case", "edit_case":
			_case_form(context.get("id", ""))
		"assign":
			_assignment_form(context)
		"report":
			_report_form(context)
		"verify", "close_case":
			_case_confirmation(kind, context)
		"call":
			_phone_dialog()
		"wallpaper":
			_wallpaper_dialog()
		"shop_checkout":
			_shop_checkout_dialog()


func _shop_checkout_dialog() -> void:
	for group in ShopWindow.GROUP_LABELS:
		var shown := false
		for id in shop_account.cart:
			var product: Dictionary = ShopAccount.PRODUCTS[id]
			if product.group != group:
				continue
			if not shown:
				TerminalUI.status_label(modal_body, ShopWindow.GROUP_LABELS[group], "Open", 13)
				shown = true
			TerminalUI.wrapped(modal_body, "%s ×%d" % [product.name, shop_account.cart[id].quantity], 14)
	var total := shop_account.total()
	TerminalUI.status_label(modal_body, "К оплате: " + shop_account.money(total), "Verified", 18)
	TerminalUI.muted(modal_body, "Баланс после покупки: " + shop_account.money(shop_account.balance - total))
	shop_confirmation_error = TerminalUI.status_label(modal_body, "", "Urgent")
	shop_confirm = _button(modal_buttons, "Оформить заказ", _confirm_shop_order, "", "check", 38)
	TerminalUI.emphasis(shop_confirm)
	_update_shop()
	_cancel_button().grab_focus()


func _confirm_shop_order() -> void:
	var numbers := shop_account.checkout(session.minute)
	if numbers.is_empty():
		_update_shop()
		return
	_close_dialog()
	shop_view.show_order(numbers[0])
	_play_cue("report_confirmed")


func _wallpaper_dialog() -> void:
	var row := TerminalUI.row(modal_body, 12)
	var choices := TerminalUI.scrolling(row)
	var list := choices.get_parent() as ScrollContainer
	list.custom_minimum_size = Vector2(230, 246)
	var viewer := TerminalUI.panel(row, "text_well", 6, 5)
	var preview := TextureRect.new()
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	preview.custom_minimum_size = Vector2(384, 240)
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	viewer.add_child(preview)
	var apply := _button(modal_buttons, tr("Apply Wallpaper"), _apply_wallpaper.bind(preview))
	TerminalUI.emphasis(apply)
	_cancel_button()
	var group := ButtonGroup.new()
	for id: String in WALLPAPERS:
		var choice := _button(choices, tr(WALLPAPERS[id][0]), _preview_wallpaper.bind(id, preview, apply),
			"QueueButton", "", 34)
		choice.toggle_mode = true
		choice.button_group = group
		choice.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if id == wallpaper_id:
			choice.set_pressed_no_signal(true)
			choice.grab_focus.call_deferred()
	_preview_wallpaper(wallpaper_id, preview, apply)


func _preview_wallpaper(id: String, preview: TextureRect, apply: Button) -> void:
	preview.texture = _wallpaper_texture(id)
	preview.set_meta("wallpaper_id", id)
	apply.disabled = id == wallpaper_id or preview.texture == null


func _apply_wallpaper(preview: TextureRect) -> void:
	if preview.texture == null:
		return
	wallpaper_id = preview.get_meta("wallpaper_id")
	wallpaper.texture = preview.texture
	wallpaper_changed.emit(wallpaper_id)
	_close_dialog(false)
	visible_apps.clear()
	_activate_app("")


func _case_form(id: String) -> void:
	var record := session.case_by_id(id)
	var fields := {}
	for entry in [
		["name", "Caller name"], ["phone", "Contact number"], ["address", "Reported address"],
		["unit", "Unit / entrance"], ["issue", "Reported issue (required)"],
	]:
		var field := _modal_field(tr(entry[1]), 140)
		field.text = record.get(entry[0], "")
		fields[entry[0]] = field
	fields.address.editable = str(record.get("crew", "")).is_empty()
	if not fields.address.editable:
		TerminalUI.muted(modal_body, tr("Recall the assigned crew before changing the address."), 13)
	var save := _button(modal_buttons, tr("Create Case") if id.is_empty() else tr("Save Case"), _save_case.bind(fields, id))
	save.disabled = fields.issue.text.strip_edges().is_empty()
	fields.issue.text_changed.connect(func(text: String) -> void: save.disabled = text.strip_edges().is_empty())
	_cancel_button()
	fields.name.grab_focus()


func _save_case(fields: Dictionary, id: String) -> void:
	var entry := {}
	for key: String in fields:
		entry[key] = fields[key].text
	if id.is_empty():
		id = session.create_case(entry)
	elif not session.edit_case(id, entry):
		return
	if not id.is_empty():
		apps.selected_case = id
		_close_dialog(false)
		open_app("Dispatch")


func _assignment_form(context: Dictionary) -> void:
	var record_picker := OptionButton.new()
	record_picker.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var crew_picker := OptionButton.new()
	crew_picker.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	TerminalUI.label(modal_body, tr("Confirmed case"), 13, true)
	modal_body.add_child(record_picker)
	TerminalUI.label(modal_body, tr("Available crew"), 13, true)
	modal_body.add_child(crew_picker)
	for record in session.cases:
		if record.verified and record.status != "Closed" and record.crew.is_empty():
			if not context.has("id") or context.id == record.id:
				record_picker.add_item(tr("%s · %s") % [record.id, record.address])
				record_picker.set_item_metadata(record_picker.item_count - 1, record.id)
	for crew in session.crews:
		if crew.status == "Available" and (not context.has("crew") or context.crew == crew.id):
			crew_picker.add_item(session.crew_caption(crew))
			crew_picker.set_item_metadata(crew_picker.item_count - 1, crew.id)
	record_picker.fit_to_longest_item = false
	crew_picker.fit_to_longest_item = false
	if record_picker.item_count == 0:
		record_picker.add_item(tr("No confirmed unassigned cases"))
		record_picker.disabled = true
	if crew_picker.item_count == 0:
		crew_picker.add_item(tr("No crews available"))
		crew_picker.disabled = true
	var send := _button(modal_buttons, tr("Assign"), _assign.bind(record_picker, crew_picker))
	send.disabled = record_picker.disabled or crew_picker.disabled or session.is_ended()
	_cancel_button().grab_focus()


func _assign(record: OptionButton, crew: OptionButton) -> void:
	if session.assign_crew(record.get_selected_metadata(), crew.get_selected_metadata()):
		_close_dialog()
		_play_cue("report_confirmed")


func _report_form(context: Dictionary) -> void:
	var case_id: String = context.get("id", "")
	var record := session.case_by_id(case_id)
	var address := _modal_field(tr("Incident address"), 140)
	address.text = record.get("address", "")
	var reason := _modal_field(tr("Reason for referral"), 250)
	TerminalUI.label(modal_body, tr("Priority"), 13, true)
	var priority := OptionButton.new()
	priority.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	for level in ["Routine", "Urgent"]:
		priority.add_item(tr(level))
		priority.set_item_metadata(priority.item_count - 1, level)
	modal_body.add_child(priority)
	var send := _button(modal_buttons, tr("Send Report"), _send_report.bind(address, reason, priority, case_id))
	var update := func(_text: String) -> void:
		send.disabled = session.is_ended() or address.text.strip_edges().is_empty() or reason.text.strip_edges().is_empty()
	address.text_changed.connect(update)
	reason.text_changed.connect(update)
	update.call("")
	_cancel_button()
	address.grab_focus()


func _send_report(address: LineEdit, reason: LineEdit, priority: OptionButton, case_id: String) -> void:
	if session.send_police_report(address.text, reason.text, priority.get_item_metadata(priority.selected), case_id):
		_close_dialog(false)
		open_app("Police Line")
		_play_cue("report_confirmed")


func _case_confirmation(kind: String, context: Dictionary) -> void:
	var record := session.case_by_id(context.get("id", ""))
	if kind == "verify":
		TerminalUI.wrapped(modal_body, str(record.get("address", "")), 16, true)
		TerminalUI.muted(modal_body, tr("Confirm this is the incident address."))
		_button(modal_buttons, tr("Verify Address"), _apply_case_confirmation.bind(kind, record.id))
	else:
		TerminalUI.muted(modal_body, tr("Close %s and keep its messages in the shift log?") % record.id)
		_button(modal_buttons, tr("Close Case"), _apply_case_confirmation.bind(kind, record.id))
	_cancel_button().grab_focus()


func _apply_case_confirmation(kind: String, case_id: String) -> void:
	if kind == "verify":
		session.verify_address(case_id)
	else:
		session.close_case(case_id)
	_close_dialog()


func _phone_dialog() -> void:
	var state := session.call
	TerminalUI.wrapped(modal_body, tr("%s call · %s") % [tr(state.direction), session.call_party_label()], 17, true)
	TerminalUI.muted(modal_body, tr(state.status))
	var list := TerminalUI.scrolling(modal_body)
	list.get_parent().custom_minimum_size.y = 115
	for message: Dictionary in state.messages:
		TerminalUI.wrapped(list, tr("%s · %s: %s") % [message.time, tr(message.role), message.text])
	if state.status == "Connected":
		var reply := TerminalUI.field(modal_body, tr("Speak…"))
		var send := _button(modal_buttons, tr("Send"), _speak.bind(reply))
		send.disabled = true
		reply.text_changed.connect(func(text: String) -> void: send.disabled = text.strip_edges().is_empty())
		reply.text_submitted.connect(func(_text: String) -> void: _speak(reply))
		reply.grab_focus()
	if state.status == "Ringing" and state.direction == "Incoming":
		_button(modal_buttons, tr("Answer"), session.connect_call)
		_button(modal_buttons, tr("Decline"), session.end_call)
	else:
		_button(modal_buttons, tr("End Call"), session.end_call)
	var hide_call := _button(modal_buttons, tr("Hide"), _close_dialog)
	if state.status == "Ringing":
		hide_call.grab_focus()


func _speak(reply: LineEdit) -> void:
	session.add_call_line("Dispatcher", reply.text)


func _call_changed() -> void:
	var state := session.call
	call_button.visible = not state.is_empty()
	_update_line_status()
	if state.is_empty():
		if modal_kind == "call":
			_close_dialog()
		phone.stop()
		last_call_status = ""
		_play_cue("phone_hangup")
	elif last_call_status != state.status:
		last_call_status = state.status
		if state.status == "Connected":
			phone.stop()
			_play_cue("phone_pickup")
		else:
			phone.stream = _cue("phone_incoming_loop" if state.direction == "Incoming" else "phone_ringback_loop")
			phone.play()
		if modal_kind.is_empty() or modal_kind == "call":
			_open_dialog("call", {})
	elif modal_kind == "call":
		_open_dialog("call", {})
	_refresh_page()


func _modal_field(caption: String, limit: int) -> LineEdit:
	TerminalUI.label(modal_body, caption, 13, true)
	return TerminalUI.field(modal_body, "", limit)


func _cancel_button() -> Button:
	return _button(modal_buttons, tr("Cancel"), _close_dialog)


func _close_dialog(restore_focus: bool = true) -> void:
	if is_instance_valid(modal):
		remove_child(modal)
		modal.queue_free()
	modal = null
	modal_kind = ""
	base.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	if restore_focus:
		if is_instance_valid(previous_focus) and previous_focus.is_visible_in_tree() and not previous_focus.is_queued_for_deletion():
			previous_focus.grab_focus()
		else:
			_refresh_taskbar(true)
	previous_focus = null


func _return_title() -> void:
	_close_dialog(false)
	stop_audio()
	return_to_title.emit()


func _shutdown() -> void:
	if shutting_down:
		return
	_close_dialog(false)
	shutting_down = true
	clock_timer.stop()
	phone.stop()
	_play_cue("crt_shutdown")
	var tween := create_tween()
	tween.tween_property(screen_content, "modulate", Color(0.44, 0.62, 0.51), 0.20)
	tween.tween_property(screen_content, "scale:y", 0.004, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.tween_callback(_shutdown_line)
	tween.tween_interval(0.73)
	await tween.finished
	stop_audio()
	shutdown_finished.emit()


func _shutdown_line() -> void:
	screen_content.hide()
	var line := ColorRect.new()
	line.color = Color("#c3e8bd")
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(line)
	TerminalUI.place(line, size.x * 0.0875, size.y * 0.5 - 1.0, size.x * 0.825, 2)
	var fade := create_tween()
	fade.tween_property(line, "modulate:a", 0.0, 0.19)
	fade.tween_callback(line.queue_free)


func _build_audio() -> void:
	effects = _player(&"Effects")
	ui_click = _player(&"Effects", -3.0)
	ui_click.stream = CLICK
	phone = _player(&"Effects", -3.0)
	keyboard = _player(&"Effects", -5.0)
	wind = _player(&"Ambience", -7.0)
	wind.stream = _cue("winter_wind_loop")
	wind.play()
	get_viewport().gui_focus_changed.connect(_focus_changed)


func stop_audio() -> void:
	for player in [effects, ui_click, phone, keyboard, wind]:
		player.stop()


func _player(bus: StringName, volume: float = 0.0) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = bus
	player.volume_db = volume
	add_child(player)
	return player


func _button(parent: Node, caption: String, action: Callable, kind: String = "",
		pictogram: String = "", height: int = 32, icon_size: int = 16) -> Button:
	var result := TerminalUI.button(parent, caption, action, kind, pictogram, height, icon_size)
	result.button_down.connect(_click)
	return result


func _connect_page_audio(app_page: Control) -> void:
	for button: Button in app_page.find_children("*", "Button", true, false):
		button.button_down.connect(_click)


func _click() -> void:
	ui_click.play()


func _focus_changed(control: Control) -> void:
	if control is LineEdit and is_ancestor_of(control) and not control.gui_input.is_connected(_play_typing):
		control.gui_input.connect(_play_typing)


func _play_typing(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and (event.unicode >= 32 or event.keycode == KEY_BACKSPACE):
		var variants := ["typing_a", "typing_b", "typing_c"]
		keyboard.stream = _cue(variants[_typing_variant])
		_typing_variant = (_typing_variant + 1) % variants.size()
		keyboard.play()


func _cue(filename: String) -> AudioStream:
	return load(SOUND_PATH + filename + ".wav") as AudioStream


func _play_cue(filename: String) -> void:
	effects.stream = _cue(filename)
	effects.play()
