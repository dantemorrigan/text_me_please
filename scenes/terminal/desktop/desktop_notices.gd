extends RefCounted
## Glue between game events and DispatchNotifications: which events become notifications,
## whether the player is already reading them, and where clicking a notification leads.

var offline_notified: Dictionary[int, bool] = {}
var delivery_notified: Dictionary[int, bool] = {}

var _desktop: DispatchDesktop
var _last_channel := 0


func _init(desktop: DispatchDesktop) -> void:
	_desktop = desktop


func restore(data: Dictionary) -> void:
	offline_notified.assign(data.offline_notified)
	delivery_notified.assign(data.delivery_notified)


func post(app: String, target: String, title: String, detail: String) -> void:
	var d := _desktop
	var apps := d.apps
	if app == "Dispatch" and target.begins_with("case/") \
			and d.session.case_by_id(target.trim_prefix("case/")).get("status") == "Closed":
		return
	var reading := false
	if d.active_app == app and not is_instance_valid(d.modal) and not d.main_popup.visible:
		match app:
			"Crews":
				reading = target == apps.selected_crew and _at_end("crew/" + target)
			"Police Line":
				reading = _at_end("police")
			"Cameras":
				reading = target == "channel/" + str(d.surveillance.selected) and title != L10n.t("Шаги в коридоре")
	var preview := detail if detail not in [":cry:", ":sad:", ":smile:"] else L10n.t("Отправлен смайлик")
	d._notifications.post(app, target, title, preview, reading)


func receive_resident_message(case_id: String, detail: String) -> void:
	var d := _desktop
	var record := d.session.case_by_id(case_id)
	if record.is_empty():
		return
	var target := "case/" + case_id
	var is_emoji := detail in [":cry:", ":sad:", ":smile:"]
	if is_emoji and int(d._notifications.unread.get("Dispatch", {}).get(target, 0)) > 0:
		return
	var resident_name: String = str(record.get("name", ""))
	var title: String = resident_name if not resident_name.is_empty() else L10n.t("Resident")
	var preview := L10n.t("Отправлен смайлик") if is_emoji else detail
	d._notifications.post("Dispatch", target, title, preview, false)


func clear_case(case_id: String) -> void:
	var record := _desktop.session.case_by_id(case_id)
	if record.get("resolution", "") in ["resolved", "failed", "expired"]:
		return
	_desktop._notifications.mark_read("Dispatch", "case/" + case_id)


func open(app: String, target: String) -> void:
	var d := _desktop
	if is_instance_valid(d._scare) or d.shutting_down or d.rebooting:
		return
	if is_instance_valid(d.modal):
		if d.modal_kind != "call" and d.modal_kind not in DispatchDesktop.SIDE_ACTIVITIES:
			return
		d._close_dialog(false)
	if app == "Запасы" or app == L10n.t("Запасы"):
		d._notifications.mark_read(app, target)
		d._open_dialog("room", {})
		return
	match app:
		"Dispatch":
			if target == "generator":
				d._notifications.mark_read(app, target)
				d.open_app("Monitoring")
				return
			if target == PersonalInbox.TARGET:
				d.apps.show_personal()
			else:
				d.apps.show_case(target.trim_prefix("case/"), false)
		"Crews":
			d.apps.selected_crew = target
		"Cameras":
			d.surveillance.select(int(target.trim_prefix("channel/")))
	d.open_app(app)
	d._notifications.mark_read(app, target)


func receive_personal_message() -> void:
	var d := _desktop
	var inbox := d.personal_inbox
	var reading := d.active_app == "Dispatch" and d.apps.showing_personal and not is_instance_valid(d.modal) \
		and not d.main_popup.visible
	d._notifications.post("Dispatch", PersonalInbox.TARGET, L10n.t("Личное сообщение"), inbox.contact_name(), reading)
	if inbox.is_blue_cat() and inbox.messages.size() > 1:
		return
	d.audio.play_personal_ambience()


func post_supply_warning(need: String, title: String, detail: String) -> void:
	_desktop._notifications.post(L10n.t("Запасы"), need, title, detail, _desktop.modal_kind == "break_room")


func open_delivery_camera() -> void:
	_desktop.surveillance.select(0)
	_desktop.open_app("Cameras")


func on_order_received() -> void:
	_desktop._notifications.mark_read("Cameras", "channel/0")
	_desktop.audio.play_event("parcel_received")


func _at_end(channel: String) -> bool:
	return _desktop.apps.message_positions.get(channel, {}).get("at_end", true)


func notify_camera_faults() -> void:
	var d := _desktop
	var surveillance := d.surveillance
	if d.night is NightTwo and (d.night as NightTwo).outage:
		return
	if _last_channel != surveillance.selected:
		_last_channel = surveillance.selected
		if d.active_app == "Cameras":
			d._notifications.mark_read("Cameras", "channel/" + str(_last_channel))
	for index in range(SurveillanceSystem.CHANNELS.size()):
		var state := surveillance.signal_state(index)
		if state == SurveillanceSystem.SignalState.OFFLINE and not offline_notified.has(index):
			offline_notified[index] = true
			d.audio.play_camera_lost(d.active_app == "Cameras" and surveillance.selected == index)
			post("Cameras", "channel/" + str(index), L10n.t("Камера %02d без сигнала") % (index + 1),
				L10n.t("Открой канал и перезагрузи камеру."))
		elif state == SurveillanceSystem.SignalState.ONLINE:
			offline_notified.erase(index)


func notify_deliveries() -> void:
	var d := _desktop
	var shop := d.shop_account
	if d.night is NightFour:
		return
	var courier_arrived := false
	for order in shop.orders:
		var number: int = order.number
		if order.status == "arrived" and not delivery_notified.has(number):
			delivery_notified[number] = true
			courier_arrived = true
			if d.night is NightThree:
				post("Cameras", "channel/0", NightThree.ENTRANCE_KNOCK, NightThree.ENTRANCE_VISITOR)
			else:
				post("Cameras", "channel/0", shop.order_caption(number) + L10n.t(" у входа"), L10n.t("Курьер ждёт у наружной двери."))
	if courier_arrived:
		d.audio.courier_knock.play()
