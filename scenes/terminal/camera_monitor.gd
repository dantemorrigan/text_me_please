class_name CameraMonitor
extends VBoxContainer

signal restart_requested(index: int)
signal order_received
signal intercom_requested
signal blue_cat_clicked

const ASSETS := "res://assets/terminal/cameras/"
const FRAME := preload("res://assets/terminal/cameras/components/camera_frame_544x408.png")
const FEED_SHADER := preload("res://scenes/terminal/camera_feed.gdshader")
const SIGNAL_GLITCH := preload("res://scenes/terminal/camera_signal_glitch.gdshader")
const CORRIDOR_FIGURE := preload("res://assets/terminal/room/peephole_figure_layer.png")
const SIGNAL_GLITCH_SOUND := preload("res://assets/audio/dispatch/crt_static_burst.wav")
const SIGNAL_GLITCH_SECONDS := 0.42
const CAMERA_BLUE := Color("#9ddde7")
const SERVICE_BLUE := Color("#a7bbe1")

var night_two: NightTwo
var maintenance: VBoxContainer
var visitor_panel: VBoxContainer
var visitor_hint: Label
var visitor_police: Button
var system: SurveillanceSystem
var session: DispatchSession
var shop_account: ShopAccount
var preview_upgrade := false:
	set(value):
		preview_upgrade = value
		if is_node_ready():
			_refresh_quality()
var tabs: Array[Button] = []
var picture: TextureRect
var video: VideoStreamPlayer
var timestamp: Label
var fault: CenterContainer
var fault_title: Label
var fault_hint: Label
var location: Label
var channel_name: Label
var quality_label: Label
var signal_label: Label
var signal_indicator: ColorRect
var door_section: VBoxContainer
var door_label: Label
var door_indicator: ColorRect
var door_hint: Label
var door_button: Button
var lock_button: Button
var restart_button: Button
var delivery_button: Button
var delivery_hint: Label
var verify_delivery: Button
var _checked_visitor := -1

var _viewed_index := -1
var _courier_waiting := false
var _glitch: ColorRect
var _glitch_timer: Timer
var _glitch_audio: AudioStreamPlayer
var _phantom_tween: Tween
var _phantom_active := false
var _phantom_channel := -1
var _blue_cat_hotspot: Button
var _feed_material: ShaderMaterial


func _ready() -> void:
	# No fixed minimum width: a long hint or a wide button must never push the window past the screen.
	var layout := TerminalUI.column(self, 8)
	layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var navigation := TerminalUI.row(layout, 6)
	navigation.custom_minimum_size.y = 35
	for index in range(SurveillanceSystem.CHANNELS.size()):
		var tab := TerminalUI.button(navigation, _channel_number(index), system.select.bind(index),
			"TabButton", "", 35)
		tab.custom_minimum_size.x = 132
		tab.set_meta("guide_target", "camera/" + str(index))
		tabs.append(tab)
	delivery_hint = TerminalUI.label(navigation, "", 13, true)
	delivery_hint.add_theme_color_override("font_color", TerminalUI.AMBER)
	delivery_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	delivery_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	delivery_hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	delivery_hint.custom_minimum_size.x = 24
	delivery_hint.mouse_filter = Control.MOUSE_FILTER_PASS
	delivery_button = TerminalUI.button(navigation, L10n.t("Получить заказ"), _receive_order, "", "cart", 34)
	TerminalUI.emphasis(delivery_button)
	verify_delivery = TerminalUI.button(navigation, L10n.t("Сверить заказ"), _check_visitor, "", "check", 34)
	TerminalUI.emphasis(verify_delivery, CAMERA_BLUE)
	var content := TerminalUI.row(layout, 10)
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_build_monitor(content)
	_build_controls(content)
	system.changed.connect(_refresh)
	session.clock_changed.connect(_update_timestamp)
	if night_two != null:
		night_two.visitor_changed.connect(_on_visitor_changed)
		night_two.power_changed.connect(_refresh)
		night_two.lock_load_changed.connect(_refresh)
		session.changed.connect(_refresh_visitor)
	if shop_account != null:
		_courier_waiting = not shop_account.entrance_order().is_empty()
		shop_account.changed.connect(_on_delivery_changed)
	_update_timestamp()
	_refresh()


func _build_monitor(parent: Node) -> void:
	var aspect := AspectRatioContainer.new()
	aspect.ratio = 4.0 / 3.0
	aspect.stretch_mode = AspectRatioContainer.STRETCH_FIT
	aspect.alignment_horizontal = AspectRatioContainer.ALIGNMENT_CENTER
	aspect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(aspect)
	var screen := Control.new()
	aspect.add_child(screen)
	screen.clip_contents = true
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var background := ColorRect.new()
	background.color = Color("#0d1512")
	_fill(screen, background, 8, 6)
	_feed_material = ShaderMaterial.new()
	_feed_material.shader = FEED_SHADER
	_feed_material.set_shader_parameter("corridor_figure", CORRIDOR_FIGURE)
	picture = _texture(screen, null, 8, 6)
	picture.material = _feed_material
	video = VideoStreamPlayer.new()
	video.material = _feed_material
	video.expand = true
	video.loop = true
	video.bus = &"Effects"
	video.volume_db = -8.0
	video.hide()
	_fill(screen, video, 8, 6)
	_glitch = ColorRect.new()
	var glitch_material := ShaderMaterial.new()
	glitch_material.shader = SIGNAL_GLITCH
	_glitch.material = glitch_material
	_glitch.hide()
	_fill(screen, _glitch, 8, 6)
	_glitch_timer = Timer.new()
	_glitch_timer.one_shot = true
	_glitch_timer.timeout.connect(_refresh)
	add_child(_glitch_timer)
	_glitch_audio = AudioStreamPlayer.new()
	_glitch_audio.bus = &"Effects"
	_glitch_audio.stream = SIGNAL_GLITCH_SOUND
	add_child(_glitch_audio)
	_texture(screen, FRAME)
	_blue_cat_hotspot = Button.new()
	_blue_cat_hotspot.flat = true
	_blue_cat_hotspot.focus_mode = Control.FOCUS_NONE
	_blue_cat_hotspot.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		_blue_cat_hotspot.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	_blue_cat_hotspot.anchor_left = 0.55
	_blue_cat_hotspot.anchor_top = 0.52
	_blue_cat_hotspot.anchor_right = 0.76
	_blue_cat_hotspot.anchor_bottom = 0.88
	_blue_cat_hotspot.pressed.connect(func() -> void: blue_cat_clicked.emit())
	_blue_cat_hotspot.hide()
	screen.add_child(_blue_cat_hotspot)
	var bottom_tag := _tag(screen)
	bottom_tag.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	bottom_tag.offset_left = -169
	bottom_tag.offset_right = -17
	bottom_tag.offset_top = -39
	bottom_tag.offset_bottom = -13
	timestamp = _monitor_label(bottom_tag)
	timestamp.add_theme_color_override("font_color", TerminalUI.SOFT)

	fault = CenterContainer.new()
	_fill(screen, fault, 12, 12)
	var fault_text := TerminalUI.column(fault, 6)
	fault_title = TerminalUI.label(fault_text, "", 23, true)
	fault_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fault_hint = TerminalUI.label(fault_text, "", 15)
	fault_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fault_hint.add_theme_color_override("font_color", TerminalUI.SOFT)


func _build_controls(parent: Node) -> void:
	var side_scroll := ScrollContainer.new()
	side_scroll.custom_minimum_size = Vector2(290, 0)
	side_scroll.size_flags_horizontal = Control.SIZE_SHRINK_END
	side_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	parent.add_child(side_scroll)
	var side := TerminalUI.column(side_scroll, 8)
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var signal_panel := _section(side, "signal_panel", tr("Video Signal"), CAMERA_BLUE)
	signal_panel.set_meta("guide_target", "camera/signal")
	var signal_row := TerminalUI.row(signal_panel, 6)
	signal_indicator = _indicator(signal_row)
	signal_label = TerminalUI.label(signal_row, "", 15, true)
	location = TerminalUI.label(signal_panel, "", 19, true)
	location.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	location.custom_minimum_size.x = 40
	channel_name = TerminalUI.muted(signal_panel, "")
	quality_label = TerminalUI.label(signal_panel, "", 13, true)
	door_section = _section(side, "door_panel", tr("Door Control"), TerminalUI.AMBER)
	door_section.set_meta("guide_target", "camera/door")
	var door_row := TerminalUI.row(door_section, 6)
	door_indicator = _indicator(door_row)
	door_label = TerminalUI.label(door_row, "", 15, true)
	door_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	door_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	door_label.custom_minimum_size.x = 40
	door_button = TerminalUI.button(door_section, "", _toggle_door, "", "", 35)
	door_button.clip_text = true
	door_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	lock_button = TerminalUI.button(door_section, "", _toggle_lock, "", "", 35)
	lock_button.clip_text = true
	lock_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	lock_button.set_meta("guide_target", "camera/lock")
	door_hint = TerminalUI.muted(door_section, "", 13)
	maintenance = _section(side, "maintenance_panel", tr("Maintenance"), SERVICE_BLUE)
	restart_button = TerminalUI.button(maintenance, tr("Restart Camera"), _request_restart, "", "", 35)
	restart_button.clip_text = true
	restart_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	restart_button.set_meta("guide_target", "camera/restart")
	restart_button.icon = _icon("restart")
	TerminalUI.emphasis(restart_button, SERVICE_BLUE)
	restart_button.tooltip_text = tr("Selected camera only.")
	if night_two != null:
		visitor_panel = _section(side, "maintenance_panel", L10n.t("Посторонний"), TerminalUI.AMBER)
		visitor_hint = TerminalUI.wrapped(visitor_panel, "", 13)
		visitor_hint.add_theme_color_override("font_color", TerminalUI.AMBER)
		var actions := TerminalUI.row(visitor_panel, 5)
		visitor_police = TerminalUI.button(actions, L10n.t("Патруль"), _request_corridor_patrol, "", "phone", 30)
		visitor_police.clip_text = true
		visitor_police.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		visitor_police.tooltip_text = L10n.t("Вызвать патруль в диспетчерскую.")
		visitor_police.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _refresh() -> void:
	if not is_inside_tree():
		return
	var index := system.selected
	var data := system.channel(index)
	var connection := system.signal_state(index)
	var online := connection == SurveillanceSystem.SignalState.ONLINE
	var restarting := connection == SurveillanceSystem.SignalState.RESTARTING
	if index != _viewed_index or (_phantom_active and index != _phantom_channel):
		_clear_phantom()
		_viewed_index = index
		for i in range(tabs.size()):
			if i == index:
				TerminalUI.select(tabs[i], "tab", CAMERA_BLUE)
			else:
				TerminalUI.set_button_normal_style(tabs[i])
				tabs[i].remove_theme_font_override("font")
				for color in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
					tabs[i].remove_theme_color_override(color)
				var underline := tabs[i].get_node_or_null("SelectionUnderline")
				if underline != null:
					tabs[i].remove_child(underline)
					underline.queue_free()
	location.text = tr(data.location)
	channel_name.text = tr(data.name)
	_refresh_quality()
	_refresh_feed(index, online)
	fault.visible = not online
	fault_title.text = tr("Restarting Camera") if restarting else tr("No Signal")
	var signal_color := TerminalUI.GREEN if online else (TerminalUI.AMBER if restarting else TerminalUI.RED)
	fault_title.add_theme_color_override("font_color", signal_color)
	fault_hint.text = tr("Waiting for video signal…") if restarting else tr("Try restarting the camera.")
	signal_label.text = tr("Online") if online else (tr("Restarting") if restarting else tr("No Signal"))
	signal_label.add_theme_color_override("font_color", signal_color)
	signal_indicator.color = signal_color
	restart_button.disabled = restarting or (night_two != null and not night_two.can_restart_camera())
	_refresh_door(index, online)
	_refresh_delivery()
	_refresh_visitor()


func _request_corridor_patrol() -> void:
	var fifth := night_two as NightFive
	if fifth != null and system.selected == 2 and fifth.can_call_basement_patrol():
		fifth.request_basement_police()
		_refresh_visitor()
		return
	var third := night_two as NightThree
	if third != null and third.can_call_entrance_patrol():
		third.request_entrance_police()
	else:
		night_two.request_sleeper_police()
	_refresh_visitor()


func _refresh_visitor() -> void:
	if night_two == null:
		return
	var index := system.selected
	var online := system.signal_state(index) == SurveillanceSystem.SignalState.ONLINE
	var corridor := online and index == 1 and night_two.sleeper_until > session.minute
	var entrance := online and index == 0 and night_two.stranger_until > session.minute
	var third := night_two as NightThree
	var fifth := night_two as NightFive
	var suspicious := online and index == 0 and third != null and third.courier_at_door()
	if night_two is NightFour:
		suspicious = online and index == 0 and (night_two as NightFour).delivery_at_entrance()
	var intruder := index == 1 and third != null and third.intruder_in_corridor()
	var at_door := online and index == 1 and third != null and third.visitor_at_office_door()
	var basement_sleeper := online and index == 2 and fifth != null and fifth.basement_sleeper_active()
	var stairs_stalker := online and index == 2 and fifth != null and fifth.stalker_on_stairs()
	var stairs_approach := online and index == 2 and third != null and third.stairs_threat_active()
	_feed_material.set_shader_parameter("corridor_figure_visible", at_door or basement_sleeper or stairs_stalker or stairs_approach)
	_feed_material.set_shader_parameter("visitor_present", corridor or entrance or suspicious or at_door or basement_sleeper or stairs_stalker or stairs_approach)
	# Any delivery visitor gets the same patrol option, so the panel never singles out the false courier.
	var courier := index == 0 and third != null and third.delivery_visitor_at_entrance()
	var patrol_pending := third != null and third.entrance_police_at != -1
	var basement_threat := index == 2 and fifth != null and (fifth.basement_sleeper_active() or fifth.stalker_on_stairs())
	var basement_patrol_pending := fifth != null and fifth.basement_police_at != -1
	visitor_panel.get_parent().visible = corridor or intruder or courier or basement_threat
	visitor_police.visible = corridor or intruder or courier or basement_threat
	maintenance.get_parent().visible = not (corridor or intruder or courier or basement_threat)
	if courier:
		visitor_hint.text = L10n.t("Патруль в пути.") if patrol_pending else L10n.t("Не уверен в курьере? Запри дверь и вызови патруль.")
	if entrance:
		channel_name.text = L10n.t("Человек в длинном плаще") if _has_camera_upgrade() else L10n.t("Силуэт у входа")
	if corridor:
		visitor_hint.text = L10n.t("Патруль в пути.") if night_two.sleeper_police_at != -1 else L10n.t("Спит у стены.")
	if intruder:
		visitor_hint.text = L10n.t("Патруль в пути. Держи дверь запертой.") if patrol_pending else L10n.t("Шаги за дверью. Заприте её, даже если нет изображения.")
	if basement_threat:
		if fifth.basement_sleeper_active():
			visitor_hint.text = L10n.t("Патруль в пути.") if basement_patrol_pending else L10n.t("Бездомный возле генератора. Вызови патруль, пока не повредил оборудование.")
		else:
			visitor_hint.text = L10n.t("Патруль в пути.") if basement_patrol_pending else L10n.t("Посторонний поднимается по лестнице. Вызови патруль или приготовься держать дверь.")
	if basement_threat:
		visitor_police.disabled = not fifth.can_call_basement_patrol()
	elif corridor:
		visitor_police.disabled = session.dispatch_suspended or night_two.sleeper_police_at != -1
	else:
		visitor_police.disabled = third == null or not third.can_call_entrance_patrol()


func _on_visitor_changed(channel: int, present: bool) -> void:
	# A real courier's arrival also breaks the picture, so the false one must too.
	if (night_two is NightFour or (night_two is NightThree and present)) and channel == 0 and system.selected == 0 and system.signal_state(0) == SurveillanceSystem.SignalState.ONLINE:
		_play_delivery_glitch()
	_refresh()


func _refresh_feed(index: int, online: bool) -> void:
	if index != 0 or not online:
		_glitch_timer.stop()
		_glitch_audio.stop()
	if not _glitch_timer.is_stopped():
		return
	_glitch.hide()
	video.paused = false
	picture.texture = system.feed(index, _courier_waiting) if online else null
	if is_instance_valid(_blue_cat_hotspot):
		_blue_cat_hotspot.visible = index == 2 and online and picture.texture != null \
			and picture.texture.resource_path.ends_with("cam_03_blue_cat.jpg")
	var clip := system.feed_video(index, _courier_waiting) if online else null
	if clip == video.stream:
		return
	video.stop()
	video.stream = clip
	video.visible = clip != null
	if clip != null:
		video.play()


func _on_delivery_changed() -> void:
	if not is_inside_tree():
		return
	_refresh_quality()
	var waiting := not shop_account.entrance_order().is_empty()
	if waiting != _courier_waiting:
		_courier_waiting = waiting
		if not night_two is NightFour and system.selected == 0 and system.signal_state(0) == SurveillanceSystem.SignalState.ONLINE:
			_play_delivery_glitch()
	_refresh_delivery()


func _play_delivery_glitch() -> void:
	video.paused = true
	_glitch.show()
	_glitch_timer.start(SIGNAL_GLITCH_SECONDS)
	_glitch_audio.play()


func _refresh_quality() -> void:
	var installed := _has_camera_upgrade()
	_feed_material.set_shader_parameter("upgraded", installed or preview_upgrade)
	quality_label.text = L10n.t("Предпросмотр улучшения") if preview_upgrade else (L10n.t("Улучшенная камера") if installed else L10n.t("Базовая камера"))
	quality_label.add_theme_color_override("font_color", CAMERA_BLUE if installed or preview_upgrade else TerminalUI.AMBER)


func _has_camera_upgrade() -> bool:
	var target := "camera_%02d" % (system.selected + 1)
	return shop_account != null and shop_account.equipment_status("camera", target) == "installed"


func _refresh_door(index: int, online: bool) -> void:
	var observation_only: bool = system.channel(index).door == &""
	door_section.get_parent().visible = not observation_only
	if observation_only:
		return
	var state := system.door_state(index)
	var is_open := state == SurveillanceSystem.Door.OPEN
	var is_locked := state == SurveillanceSystem.Door.LOCKED
	door_button.text = tr("Close Door") if is_open else tr("Open Door")
	door_button.icon = _icon("door_close" if is_open else "door")
	lock_button.text = tr("Unlock Door") if is_locked else tr("Lock Door")
	lock_button.icon = _icon("unlock" if is_locked else "lock")
	TerminalUI.emphasis(door_button, TerminalUI.GREEN if is_open else TerminalUI.AMBER)
	TerminalUI.emphasis(lock_button, TerminalUI.AMBER if is_locked else TerminalUI.RED)
	var outage_blocked := night_two != null and night_two.outage and not system.emergency_doors
	var can_control := system.can_control_door(index) and not outage_blocked
	door_button.disabled = not can_control or is_locked
	lock_button.disabled = not can_control or is_open or (not is_locked and not system.can_engage_lock(index))
	var door_color := TerminalUI.SOFT
	if observation_only:
		door_label.text = tr("Observation Only")
		door_hint.text = ""
	elif (not online and not can_control) or system.doors_without_power or outage_blocked:
		door_label.text = tr("Door Status Unavailable")
		door_hint.text = ""
		door_color = TerminalUI.AMBER
	else:
		door_label.text = tr("Door Open") if is_open else (tr("Door Locked") if is_locked else tr("Closed, Unlocked"))
		door_color = TerminalUI.RED if is_open else (TerminalUI.GREEN if is_locked else TerminalUI.AMBER)
		if is_open:
			door_hint.text = tr("Close the door before locking.")
		elif is_locked:
			door_hint.text = tr("Unlock the door before opening.")
		elif system.emergency_doors:
			door_hint.text = L10n.t("Резервное питание замков.")
		else:
			door_hint.text = L10n.t("Закрыта на защёлку — не остановит вторжение. Запри дверь.")
	door_label.add_theme_color_override("font_color", door_color)
	door_indicator.color = door_color
	if night_two != null and not observation_only:
		var warning := night_two.lock_load_hint(index)
		if not warning.is_empty():
			door_hint.text = warning
		door_hint.add_theme_color_override("font_color", TerminalUI.AMBER if not warning.is_empty() else TerminalUI.SOFT)
	door_hint.visible = not door_hint.text.is_empty()


func _refresh_delivery() -> void:
	_fill_delivery()
	delivery_hint.tooltip_text = delivery_hint.text


func _fill_delivery() -> void:
	if night_two is NightFour:
		var fourth := night_two as NightFour
		var at_entrance := system.selected == 0 and fourth.delivery_at_entrance()
		delivery_button.visible = at_entrance
		delivery_button.disabled = not _can_receive_order()
		delivery_button.tooltip_text = L10n.t("Открой наружную дверь, чтобы забрать доставку.") if delivery_button.disabled else ""
		verify_delivery.text = L10n.t("Домофон")
		verify_delivery.visible = at_entrance
		verify_delivery.disabled = not fourth.intercom_available()
		verify_delivery.tooltip_text = L10n.t("Нет питания домофона.") if verify_delivery.disabled else L10n.t("Спросить номер и состав заказа.")
		delivery_hint.text = L10n.t("Посетитель у входа")
		delivery_hint.visible = at_entrance
		return
	var order := shop_account.entrance_order() if shop_account != null else {}
	var third := night_two as NightThree
	var impostor := system.selected == 0 and third != null and third.courier_at_door()
	var waiting := system.selected == 0 and not order.is_empty() and not impostor
	var online := system.signal_state(0) == SurveillanceSystem.SignalState.ONLINE
	# From night three any visitor can be checked the same way, so the button itself never gives the impostor away.
	var visitor_key := -1
	if impostor:
		visitor_key = third.courier_until
	elif waiting and third != null:
		visitor_key = 100000 + int(order.number)
	var checked := visitor_key != -1 and _checked_visitor == visitor_key
	delivery_button.visible = waiting or impostor
	verify_delivery.text = L10n.t("Сверить заказ")
	verify_delivery.visible = visitor_key != -1 and online and not checked
	delivery_hint.visible = waiting or (impostor and online)
	delivery_hint.add_theme_color_override("font_color", TerminalUI.RED if impostor and checked \
		else (TerminalUI.GREEN if waiting and checked else TerminalUI.AMBER))
	if impostor:
		if checked:
			delivery_hint.text = third.false_delivery_verdict()
		else:
			delivery_hint.text = L10n.t("Коробка без этикетки") if _has_camera_upgrade() else L10n.t("Посетитель у входа")
		delivery_button.disabled = true
		delivery_button.tooltip_text = L10n.t("Для получения заказа откройте наружную дверь.")
	if waiting:
		var caption := shop_account.order_caption(order.number)
		if third == null:
			delivery_hint.text = L10n.t("%s у входа") % caption
		elif checked:
			delivery_hint.text = L10n.t("%s подтверждён") % caption
		else:
			delivery_hint.text = (L10n.t("На коробке этикетка %s") % caption) if _has_camera_upgrade() else L10n.t("Посетитель у входа")
		delivery_button.disabled = not _can_receive_order()
		if third != null and third.intruder_in_corridor():
			delivery_button.tooltip_text = L10n.t("Пока в коридоре посторонний, держи дверь запертой.")
		elif not _glitch_timer.is_stopped():
			delivery_button.tooltip_text = L10n.t("Подождите, пока восстановится изображение.")
		elif delivery_button.disabled:
			delivery_button.tooltip_text = L10n.t("Для получения заказа откройте наружную дверь.")
		else:
			delivery_button.tooltip_text = ""


func _check_visitor() -> void:
	if night_two is NightFour:
		if (night_two as NightFour).intercom_available():
			intercom_requested.emit()
		return
	var third := night_two as NightThree
	if third == null:
		return
	var order := shop_account.entrance_order()
	if third.courier_at_door():
		_checked_visitor = third.courier_until
	elif not order.is_empty():
		_checked_visitor = 100000 + int(order.number)
	_refresh_delivery()


func _can_receive_order() -> bool:
	var third := night_two as NightThree
	if third != null and (third.courier_at_door() or third.intruder_in_corridor()):
		return false
	return not session.is_ended() and system.selected == 0 and system.can_control_door(0) \
		and system.door_state(0) == SurveillanceSystem.Door.OPEN and _glitch_timer.is_stopped()


func _receive_order() -> void:
	if night_two is NightFour:
		if _can_receive_order() and (night_two as NightFour).collect_delivery():
			order_received.emit()
		return
	var order := shop_account.entrance_order()
	if _can_receive_order() and not order.is_empty() and shop_account.collect_order(order.number):
		order_received.emit()


func _toggle_door() -> void:
	system.toggle_door(system.selected)


func _toggle_lock() -> void:
	system.toggle_lock(system.selected)


func _request_restart() -> void:
	restart_requested.emit(system.selected)


func _update_timestamp() -> void:
	if _phantom_active:
		return
	timestamp.text = "%s  %s" % [session.date, session.time_label()]


## Brief, non-screamer diegetic anomaly on Camera 02 or 03: a fleeting shadow and glitched timestamp
## that vanishes after half a second (or the moment the player switches channels).
func trigger_phantom_flicker() -> bool:
	if not is_inside_tree() or _phantom_active or system.selected not in [1, 2]:
		return false
	if system.signal_state(system.selected) != SurveillanceSystem.SignalState.ONLINE:
		return false
	var third := night_two as NightThree
	if system.selected == 1 and third != null and (third.intruder_in_corridor() or third.visitor_at_office_door()):
		return false
	_phantom_active = true
	_phantom_channel = system.selected
	var idx := system.selected
	if idx == 1:
		_feed_material.set_shader_parameter("corridor_figure_visible", true)
	else:
		picture.modulate = Color(0.58, 0.68, 0.64, 1.0)
	timestamp.text = "??/??/1999  --:--" if idx == 2 else ("%s  %s" % [session.date, L10n.t("НЕ ОДИН")])
	timestamp.add_theme_color_override("font_color", TerminalUI.AMBER)
	var saved_vol := _glitch_audio.volume_db
	_glitch_audio.volume_db = GameSettings.scare_db(-17.0)
	_glitch_audio.play()
	_phantom_tween = create_tween()
	_phantom_tween.tween_interval(1.15)
	_phantom_tween.tween_callback(func() -> void:
		_glitch_audio.volume_db = saved_vol
		_clear_phantom()
	)
	return true


func _clear_phantom() -> void:
	if _phantom_tween != null and _phantom_tween.is_valid():
		_phantom_tween.kill()
	_phantom_tween = null
	if not _phantom_active:
		return
	_phantom_active = false
	_phantom_channel = -1
	if _feed_material != null:
		_feed_material.set_shader_parameter("corridor_figure_visible", false)
	if is_instance_valid(picture):
		picture.modulate = Color.WHITE
	if is_instance_valid(timestamp):
		timestamp.remove_theme_color_override("font_color")
		_update_timestamp()
	_refresh_visitor()


func _channel_number(index: int) -> String:
	return tr("Camera %02d") % (index + 1)


func _section(parent: Node, texture_name: String, title: String, accent: Color) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _box(texture_name, 8, 8))
	parent.add_child(panel)
	var layout := TerminalUI.column(panel, 5)
	var heading := TerminalUI.panel(layout, "section_header", 6, 3)
	var title_row := TerminalUI.row(heading, 6)
	var stripe := ColorRect.new()
	stripe.color = accent
	stripe.custom_minimum_size.x = 3
	stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_row.add_child(stripe)
	var label := TerminalUI.label(title_row, title, 15, true)
	label.add_theme_color_override("font_color", accent)
	return layout


func _indicator(parent: Node) -> ColorRect:
	var holder := CenterContainer.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(holder)
	var mark := ColorRect.new()
	mark.custom_minimum_size = Vector2(6, 6)
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(mark)
	return mark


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
