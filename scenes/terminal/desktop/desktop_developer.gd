extends RefCounted
## Developer-only clock and preview tools shown inside the developer lab dialog.

var camera_preview := false

var _desktop: DispatchDesktop
var _speed := 1


func _init(desktop: DispatchDesktop) -> void:
	_desktop = desktop


static func available() -> bool:
	return OS.is_debug_build() or OS.get_cmdline_user_args().has("--dev") or GameSettings.developer_mode()


func open_dialog() -> void:
	var d := _desktop
	d._developer_lab.build(d.modal_body, d.modal_buttons)
	d._developer_lab.fit(d._safe_rect.size)


func clock_tools(body: VBoxContainer) -> void:
	var d := _desktop
	var session := d.session
	var night := d.night
	var finish := d._button(body, L10n.t("Завершить ночь со всеми заявками"), finish_shift, "", "check")
	finish.name = "DeveloperFinishShift"
	finish.disabled = not can_finish_shift()
	finish.tooltip_text = L10n.t("Сразу зачтёт все заявки и откроет итоги с максимальной выплатой.")
	TerminalUI.emphasis(finish)

	var speed_row := TerminalUI.row(body, 10)
	TerminalUI.label(speed_row, L10n.t("Ход смены"), 14, true)
	var speed := OptionButton.new()
	speed_row.add_child(speed)
	for factor: int in [0, 1, 4, 10]:
		speed.add_item(L10n.t("Пауза") if factor == 0 else "×%d" % factor, factor)
	speed.select(speed.get_item_index(_speed))
	speed.disabled = session.is_ended()
	speed.item_selected.connect(func(index: int) -> void: _set_speed(speed.get_item_id(index)))

	var checkpoints := {DispatchSession.SHIFT_END: L10n.t("Итоги смены")}
	if night != null:
		for event: Dictionary in night.incidents():
			checkpoints[event.minute] = event.issue
		checkpoints.merge(night.checkpoints())
		if night.has_boss_debrief():
			checkpoints[night.debrief_minute()] = L10n.t("Звонок начальника перед концом смены")
	var minutes := checkpoints.keys()
	minutes.sort()
	var jump_row := TerminalUI.row(body, 8)
	var jump := OptionButton.new()
	jump.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	jump_row.add_child(jump)
	for minute: int in minutes:
		if minute > session.minute:
			jump.add_item(checkpoints[minute], minute)
	jump.clip_text = true
	jump.fit_to_longest_item = false
	if jump.item_count == 0:
		jump.add_item(L10n.t("Смена завершена"))
		jump.disabled = true
	var go := d._button(jump_row, L10n.t("Перейти"), func() -> void: _advance_to(jump.get_selected_id()))
	go.disabled = jump.disabled
	d._button(jump_row, L10n.t("+15 мин"), func() -> void: _advance_to(session.minute + 15)).disabled = session.is_ended()

	var preview := CheckBox.new()
	preview.text = L10n.t("Предпросмотр улучшенной камеры")
	preview.button_pressed = camera_preview
	preview.toggled.connect(func(value: bool) -> void:
		camera_preview = value
		if is_instance_valid(d.camera_view):
			d.camera_view.preview_upgrade = value
	)
	body.add_child(preview)
	var scare_row := TerminalUI.row(body, 8)
	var attacker := OptionButton.new()
	attacker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	attacker.add_item(L10n.t("Ложный курьер"))
	attacker.add_item(L10n.t("Посетитель в плаще"))
	scare_row.add_child(attacker)
	d._button(scare_row, L10n.t("Проверить скример"), func() -> void:
		d._show_attacker("coat" if attacker.selected == 1 else "courier", true, true)
	)


func can_finish_shift() -> bool:
	var d := _desktop
	return available() and d.night != null and not d.session.is_ended() and not d.night.failed() \
		and not d.shutting_down and not d.rebooting and not is_instance_valid(d._scare)


func finish_shift() -> void:
	if can_finish_shift():
		_desktop.night.finish_shift_with_all_cases()


func _set_speed(factor: int) -> void:
	var d := _desktop
	if d.session.is_ended():
		return
	_speed = factor
	if factor == 0:
		d.clock_timer.stop()
	else:
		var normal_step := NightOne.MINUTE_SECONDS if d.night != null else DispatchDesktop.GAME_MINUTE_SECONDS
		d.clock_timer.start(normal_step / float(factor))


func _advance_to(minute: int) -> void:
	_desktop._close_dialog(false)
	_desktop.session.advance_minutes(minute - _desktop.session.minute)
