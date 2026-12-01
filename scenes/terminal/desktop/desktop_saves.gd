extends RefCounted
## Autosave, manual save and the restart checkpoint of the current night.

var night_start: Dictionary

var _desktop: DispatchDesktop
var _autosave_timer: Timer


func _init(desktop: DispatchDesktop) -> void:
	_desktop = desktop


## Remembers how the night began, so "restart night" can rebuild it.
func capture_night_start(loaded_shift: Dictionary) -> void:
	var d := _desktop
	var shop := d.shop_account
	var saved_start: Dictionary = loaded_shift.get("night_start", {})
	if saved_start.get("shop", {}).get("shift", 0) == shop.shift:
		night_start = saved_start.duplicate(true)
		return
	night_start = {
		"shop": shop.snapshot(), "carried_cases": d.night.carried_cases.duplicate(true),
		"johnny_angry": (d.night as NightTwo).johnny_angry if d.night is NightTwo else false,
		"personal": d.personal_carryover.duplicate(true),
	}
	night_start.shop.paid_shift = mini(night_start.shop.paid_shift, shop.shift - 1)


func save_data() -> Dictionary:
	var d := _desktop
	var apps := d.apps
	return {
		"night_start": night_start.duplicate(true),
		"session": d.session.snapshot(), "shop": d.shop_account.snapshot(), "night": d.night.snapshot(),
		"personal": d.personal_inbox.snapshot(), "replies": apps.replies.snapshot(), "cameras": d.surveillance.snapshot(),
		"desktop": {
			"active_app": d.active_app, "opened": d.opened, "visible_apps": d.visible_apps,
			"unread": d._notifications.unread, "offline_notified": d.notices.offline_notified,
			"notification_previews": d._notifications.snapshot_previews(),
			"delivery_notified": d.notices.delivery_notified, "selected_case": apps.selected_case,
			"transcript_case": apps.transcript_case, "showing_personal": apps.showing_personal,
			"selected_crew": apps.selected_crew,
		},
	}


func bind_autosave() -> void:
	var d := _desktop
	var session := d.session
	_autosave_timer = Timer.new()
	_autosave_timer.one_shot = true
	_autosave_timer.wait_time = 0.6
	_autosave_timer.timeout.connect(save_automatically)
	d.add_child(_autosave_timer)
	session.changed.connect(queue_autosave)
	session.call_changed.connect(queue_autosave)
	d.shop_account.changed.connect(queue_autosave)
	d.surveillance.changed.connect(queue_autosave)
	d.personal_inbox.changed.connect(queue_autosave)
	session.shift_ended.connect(save_automatically)
	session.clock_changed.connect(_on_clock_changed)


# A method rather than a lambda: a lambda would keep this helper alive after the desktop is freed.
func _on_clock_changed() -> void:
	if _desktop.session.minute % 5 == 0:
		queue_autosave()


func queue_autosave() -> void:
	if not _desktop.shutting_down and is_instance_valid(_autosave_timer) and _autosave_timer.is_stopped():
		_autosave_timer.start()


func save_automatically() -> void:
	if not _desktop.saving_enabled or _desktop.night == null:
		return
	if is_instance_valid(_autosave_timer):
		_autosave_timer.stop()
	var error := ShiftSaves.write(ShiftSaves.AUTO, save_data())
	if error != OK:
		push_warning(L10n.t("Не удалось создать автосохранение: ") + error_string(error))


func build_manual_save_dialog() -> void:
	var d := _desktop
	TerminalUI.label(d.modal_body, L10n.t("Ночь %d · %s") % [d.shop_account.shift, d.session.time_label()], 17, true)
	if ShiftSaves.exists(ShiftSaves.MANUAL):
		TerminalUI.muted(d.modal_body, L10n.t("Это заменит предыдущее ручное сохранение."))
	var result := TerminalUI.label(d.modal_body, "", 14)
	TerminalUI.emphasis(d._button(d.modal_buttons, L10n.t("Сохранить"), func() -> void:
		var error := ShiftSaves.write(ShiftSaves.MANUAL, save_data())
		result.text = L10n.t("Сохранено.") if error == OK else L10n.t("Не удалось сохранить смену.")
		result.add_theme_color_override("font_color", TerminalUI.GREEN if error == OK else TerminalUI.AMBER)
	))
	d._button(d.modal_buttons, L10n.t("Закрыть"), d._close_dialog).grab_focus()
