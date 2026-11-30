class_name CameraMonitor
extends VBoxContainer

signal restart_requested(index: int)

const ASSETS := "res://assets/terminal/cameras/"
const FRAME := preload("res://assets/terminal/cameras/components/camera_frame_544x408.png")

var system: SurveillanceSystem
var session: DispatchSession
var tabs: Array[Button] = []
var picture: TextureRect
var osd: Label
var timestamp: Label
var fault: CenterContainer
var fault_title: Label
var fault_hint: Label
var location: Label
var channel_name: Label
var signal_label: Label
var door_label: Label
var door_hint: Label
var door_button: Button
var lock_button: Button
var restart_button: Button

var _viewed_index := -1


func _ready() -> void:
	var layout := TerminalUI.column(self, 8)
	layout.custom_minimum_size.x = 850
	layout.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var navigation := TerminalUI.row(layout, 6)
	for index in range(SurveillanceSystem.CHANNELS.size()):
		var tab := TerminalUI.button(navigation, _channel_number(index), system.select.bind(index),
			"TabButton", "", 35)
		tab.custom_minimum_size.x = 132
		tabs.append(tab)
	var content := TerminalUI.row(layout, 10)
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_build_monitor(content)
	_build_controls(content)
	system.changed.connect(_refresh)
	session.clock_changed.connect(_update_timestamp)
	_update_timestamp()
	_refresh()


func _build_monitor(parent: Node) -> void:
	var aspect := AspectRatioContainer.new()
	aspect.ratio = 4.0 / 3.0
	aspect.stretch_mode = AspectRatioContainer.STRETCH_FIT
	aspect.alignment_horizontal = AspectRatioContainer.ALIGNMENT_BEGIN
	aspect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(aspect)
	var screen := Control.new()
	aspect.add_child(screen)
	screen.clip_contents = true
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var background := ColorRect.new()
	background.color = Color("#0d1512")
	_fill(screen, background, 8, 6)
	picture = _texture(screen, null, 8, 6)
	_texture(screen, FRAME)
	var top_tag := _tag(screen)
	TerminalUI.place(top_tag, 17, 13, 119, 26)
	osd = _monitor_label(top_tag)
	var bottom_tag := _tag(screen)
	bottom_tag.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	bottom_tag.offset_left = -169
	bottom_tag.offset_right = -17
	bottom_tag.offset_top = -39
	bottom_tag.offset_bottom = -13
	timestamp = _monitor_label(bottom_tag)

	fault = CenterContainer.new()
	_fill(screen, fault, 12, 12)
	var fault_text := TerminalUI.column(fault, 6)
	fault_title = TerminalUI.label(fault_text, "", 23, true)
	fault_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fault_hint = TerminalUI.label(fault_text, "", 15)
	fault_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fault_hint.add_theme_color_override("font_color", TerminalUI.SOFT)


func _build_controls(parent: Node) -> void:
	var side := TerminalUI.column(parent, 8)
	side.custom_minimum_size.x = 290
	var signal_panel := _section(side, "signal_panel", tr("Video Signal"))
	signal_label = TerminalUI.status_label(signal_panel, "", "")
	location = TerminalUI.label(signal_panel, "", 19, true)
	channel_name = TerminalUI.muted(signal_panel, "")
	var door_panel := _section(side, "door_panel", tr("Door Control"))
	door_label = TerminalUI.status_label(door_panel, "", "")
	door_button = TerminalUI.button(door_panel, "", _toggle_door, "", "", 35)
	lock_button = TerminalUI.button(door_panel, "", _toggle_lock, "", "", 35)
	door_hint = TerminalUI.muted(door_panel, "", 13)
	var maintenance := _section(side, "maintenance_panel", tr("Maintenance"))
	restart_button = TerminalUI.button(maintenance, tr("Restart Camera"), _request_restart, "", "", 35)
	restart_button.icon = _icon("restart")
	TerminalUI.muted(maintenance, tr("Selected camera only."), 13)


func _refresh() -> void:
	var index := system.selected
	var data := system.channel(index)
	var connection := system.signal_state(index)
	var online := connection == SurveillanceSystem.SignalState.ONLINE
	var restarting := connection == SurveillanceSystem.SignalState.RESTARTING
	if index != _viewed_index:
		_viewed_index = index
		for i in range(tabs.size()):
			if i == index:
				TerminalUI.select(tabs[i], "tab")
			else:
				tabs[i].remove_theme_stylebox_override("normal")
				tabs[i].remove_theme_font_override("font")
				for color in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
					tabs[i].remove_theme_color_override(color)
				for child in tabs[i].get_children():
					tabs[i].remove_child(child)
					child.queue_free()
	osd.text = _channel_number(index).to_upper()
	location.text = tr(data.location)
	channel_name.text = tr(data.name)
	picture.texture = system.feed(index) if online else null
	fault.visible = not online
	fault_title.text = tr("Restarting Camera") if restarting else tr("No Signal")
	fault_title.add_theme_color_override("font_color", TerminalUI.GREEN if restarting else TerminalUI.AMBER)
	fault_hint.text = tr("Waiting for video signal…") if restarting else tr("Try restarting the camera.")
	signal_label.text = tr("Online") if online else (tr("Restarting") if restarting else tr("No Signal"))
	signal_label.add_theme_color_override("font_color", TerminalUI.GREEN if online else TerminalUI.AMBER)
	restart_button.disabled = restarting
	_refresh_door(index, online)


func _refresh_door(index: int, online: bool) -> void:
	var observation_only: bool = system.channel(index).door == &""
	var state := system.door_state(index)
	var is_open := state == SurveillanceSystem.Door.OPEN
	var is_locked := state == SurveillanceSystem.Door.LOCKED
	door_button.text = tr("Close Door") if is_open else tr("Open Door")
	door_button.icon = _icon("door_close" if is_open else "door")
	lock_button.text = tr("Unlock Door") if is_locked else tr("Lock Door")
	lock_button.icon = _icon("unlock" if is_locked else "lock")
	door_button.disabled = not system.can_control_door(index) or is_locked
	lock_button.disabled = not system.can_control_door(index) or is_open
	if observation_only:
		door_label.text = tr("Observation Only")
		door_hint.text = ""
		door_label.add_theme_color_override("font_color", TerminalUI.SOFT)
	elif not online:
		door_label.text = tr("Door Status Unavailable")
		door_hint.text = ""
		door_label.add_theme_color_override("font_color", TerminalUI.AMBER)
	else:
		door_label.text = tr("Door Open") if is_open else (tr("Door Locked") if is_locked else tr("Closed, Unlocked"))
		door_label.add_theme_color_override("font_color", TerminalUI.AMBER if is_open else TerminalUI.GREEN)
		if is_open:
			door_hint.text = tr("Close the door before locking.")
		elif is_locked:
			door_hint.text = tr("Unlock the door before opening.")
		else:
			door_hint.text = ""
	door_hint.visible = not door_hint.text.is_empty()


func _toggle_door() -> void:
	system.toggle_door(system.selected)


func _toggle_lock() -> void:
	system.toggle_lock(system.selected)


func _request_restart() -> void:
	restart_requested.emit(system.selected)


func _update_timestamp() -> void:
	timestamp.text = "%s  %s" % [DispatchSession.DATE, session.time_label()]


func _channel_number(index: int) -> String:
	return tr("Camera %02d") % (index + 1)


func _section(parent: Node, texture_name: String, title: String) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _box(texture_name, 8, 8))
	parent.add_child(panel)
	var layout := TerminalUI.column(panel, 5)
	var heading := TerminalUI.panel(layout, "section_header", 6, 3)
	TerminalUI.label(heading, title, 15, true)
	return layout


func _box(texture_name: String, margin: int, inset: int) -> StyleBoxTexture:
	var skin := StyleBoxTexture.new()
	skin.texture = load(ASSETS + "components/" + texture_name + ".png") as Texture2D
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		skin.set_texture_margin(side, margin)
		skin.set_content_margin(side, inset)
	return skin


func _tag(parent: Node) -> PanelContainer:
	var tag := PanelContainer.new()
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.add_theme_stylebox_override("panel", _box("osd_tag_100x23", 3, 3))
	parent.add_child(tag)
	return tag


func _monitor_label(parent: Node) -> Label:
	var label := TerminalUI.label(parent, "", 12)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", TerminalUI.MONO)
	return label


func _texture(parent: Node, image: Texture2D, x: float = 0, y: float = 0) -> TextureRect:
	var view := TextureRect.new()
	view.texture = image
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_fill(parent, view, x, y)
	return view


func _fill(parent: Node, control: Control, x: float, y: float) -> void:
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(control)
	control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	control.offset_left = x
	control.offset_right = -x
	control.offset_top = y
	control.offset_bottom = -y


func _icon(filename: String) -> Texture2D:
	return load(ASSETS + "icons/" + filename + "_16.png") as Texture2D
