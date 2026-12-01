extends RefCounted
## End-of-session flows of the desktop: shift handoff, the attacker scare, returning to title,
## the crash reboot with its emergency display, and shutting the computer down.

const DesktopAudio := preload("res://scenes/terminal/desktop/desktop_audio.gd")
const EMERGENCY_DISPLAY_SECONDS := 3.0

## True from a crash reboot until the emergency display fades; the boss debrief waits for it.
var reboot_recovery := false

var _desktop: DispatchDesktop


func _init(desktop: DispatchDesktop) -> void:
	_desktop = desktop


func show_handoff(animate_failure: bool = true) -> void:
	var d := _desktop
	if d.night != null and d.night.failed():
		show_attacker((d.night as NightThree).attacker_outfit, animate_failure, false)
		return
	if d.night is NightTwo:
		d.room.refresh_power()
	d._close_dialog(false)
	d._notifications.close_center()
	d.fatigue.stop()
	d.handoff_button.show()
	d.taskbar.snake_button.hide()
	d.taskbar.position_system_menu()
	d.open_app("End of Shift")


func show_attacker(outfit: String, animate: bool, preview: bool) -> void:
	var d := _desktop
	if is_instance_valid(d._scare):
		return
	d._close_dialog(false)
	d._notifications.close_center()
	d._notifications.hide()
	d.base.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	var was_paused := d.clock_timer.paused
	var show_phone := d._call_panel.visible
	d.calls.hide()
	d.clock_timer.paused = true
	if not preview:
		d.fatigue.stop()
		d.stop_audio()
	d._scare = AttackerScare.new()
	d._scare.outfit = outfit
	d._scare.animate = animate
	d._scare.preview = preview
	d._scare.retry_requested.connect(d.restart_night_requested.emit)
	d._scare.title_requested.connect(return_title)
	d._scare.preview_closed.connect(func() -> void:
		d.remove_child(d._scare)
		d._scare.queue_free()
		d._scare = null
		d.clock_timer.paused = was_paused
		d.base.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
		d._notifications.show()
		d._open_dialog("developer", {})
		if show_phone:
			d.calls.show()
	)
	d._scare.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	d.add_child(d._scare)


func return_title() -> void:
	var d := _desktop
	d._close_dialog(false)
	d.saves.save_automatically()
	d.stop_audio()
	d.return_to_title.emit()


func reboot_terminal() -> void:
	var d := _desktop
	if d.rebooting or d.shutting_down:
		return
	d.rebooting = true
	reboot_recovery = true
	d._notifications.close_center()
	d.fatigue.stop()
	if d.modal_kind not in DispatchDesktop.ROOM_VIEWS:
		d._close_dialog(false)
	d.main_popup.hide()
	d.base.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	d.audio.phone.stream_paused = true
	d.audio.voice.stream_paused = true
	d.audio.computer_hum.stop()
	d.audio.horror.stream = DesktopAudio.REBOOT_CUT
	d.audio.horror.play()
	var screen := ColorRect.new()
	screen.color = Color("#713e38")
	screen.z_index = 18
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	d.add_child(screen)
	await d.get_tree().create_timer(0.085).timeout
	if not is_instance_valid(d):
		return
	screen.color = Color("#070908")
	await d.get_tree().create_timer(0.58).timeout
	if not is_instance_valid(d):
		return
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.add_child(center)
	var boot := TerminalUI.column(center, 13)
	var logo := TextureRect.new()
	logo.texture = DispatchDesktop.TERMINAL_OS_LOGO
	logo.custom_minimum_size.y = 48
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	boot.add_child(logo)
	var status := TerminalUI.timestamp(boot, "ВОССТАНОВЛЕНИЕ СЕАНСА…")
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.add_theme_color_override("font_color", Color("#eaaa9d"))
	d.audio.horror_ambience.stream = DesktopAudio.REBOOT_AMBIENCE
	d.audio.horror_ambience.play()
	d.audio.hard_drive_boot.play()
	await d.get_tree().create_timer(1.0).timeout
	if not is_instance_valid(d):
		return
	if d.modal_kind not in DispatchDesktop.ROOM_VIEWS:
		d.base.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	if not d.session.is_ended():
		d.opened.clear()
		d.visible_apps.clear()
		d._activate_app("")
	_show_emergency_mode()
	d.audio.computer_hum.volume_db = -32.0
	d.audio.computer_hum.play()
	d.create_tween().tween_property(d.audio.computer_hum, "volume_db", DesktopAudio.COMPUTER_HUM_DB, 0.65)
	screen.queue_free()
	d.rebooting = false


func _show_emergency_mode() -> void:
	var d := _desktop
	var wash := ColorRect.new()
	wash.name = "EmergencyDisplay"
	wash.color = Color(0.56, 0.025, 0.015, 0.34)
	wash.z_index = 12
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d.screen_content.add_child(wash)
	wash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var banner := PanelContainer.new()
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color("#321715")
	plate.border_color = Color("#d97060")
	plate.set_border_width_all(1)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		plate.set_content_margin(side, 6)
	banner.add_theme_stylebox_override("panel", plate)
	wash.add_child(banner)
	TerminalUI.place(banner, (d.size.x - 236.0) * 0.5, 21, 236, 32)
	var label := TerminalUI.timestamp(banner, "АВАРИЙНЫЙ РЕЖИМ")
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", Color("#ffc4b8"))

	var fade := d.create_tween()
	fade.tween_interval(EMERGENCY_DISPLAY_SECONDS)
	fade.tween_property(wash, "modulate:a", 0.0, 0.45)
	fade.tween_callback(func() -> void:
		wash.hide()
		wash.queue_free()
		reboot_recovery = false
		if d.shutting_down:
			return
		d.audio.phone.stream_paused = false
		d.audio.voice.stream_paused = false
		if d.night != null:
			d.night.try_scheduled_call()
	)


func shutdown() -> void:
	var d := _desktop
	if d.shutting_down:
		return
	d.shutting_down = true
	d.clock_timer.stop()
	d.saves.save_automatically()
	d.audio.phone.stop()
	d.audio.voice.stop()
	d.fatigue.stop()
	var interface := [d.base, d._notifications, d._call_panel, d._door_alarm, d._guide, d.modal, d.room.power_tint,
		d.screen_content.get_node_or_null("EmergencyDisplay")]
	var fade := d.create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	for layer: CanvasItem in interface:
		if is_instance_valid(layer) and layer.visible:
			fade.tween_property(layer, "modulate:a", 0.0, 0.32)
	await fade.finished
	if not is_instance_valid(d):
		return
	for layer: CanvasItem in interface:
		if is_instance_valid(layer):
			layer.hide()
	d._close_dialog(false)
	d.audio.play_cue("computer_power_off")
	var tween := d.create_tween()
	tween.tween_property(d.screen_content, "modulate", Color(0.44, 0.62, 0.51), 0.26)
	tween.tween_property(d.screen_content, "scale:y", 0.004, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.tween_callback(_shutdown_line)
	tween.tween_interval(0.73)
	await tween.finished
	if not is_instance_valid(d):
		return
	d.stop_audio()
	d.shutdown_finished.emit()


func _shutdown_line() -> void:
	var d := _desktop
	d.screen_content.hide()
	var line := ColorRect.new()
	line.color = Color("#c3e8bd")
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d.add_child(line)
	TerminalUI.place(line, d.size.x * 0.0875, d.size.y * 0.5 - 1.0, d.size.x * 0.825, 2)
	var fade := d.create_tween()
	fade.tween_property(line, "modulate:a", 0.0, 0.19)
	fade.tween_callback(line.queue_free)
