extends RefCounted
## Modal dialogs of the dispatch desktop: opening and closing the modal layer and the small
## system dialogs (shut down, title, wallpaper, shop checkout, intercom, snake).

const _DIALOG_CAPTIONS_RU := {
	"shutdown": "Shut Down", "title": "Return to Title", "note": "Заметка диспетчера",
	"assign": "Send Crew", "report": "Police Report",
	"close_case": "Close Case", "wallpaper": "Desktop Wallpaper",
	"shop_checkout": "Confirm Shop Order",
	"delivery_intercom": "Домофон · наружная дверь",
	"snake": "Змейка",
	"developer": "Режим разработчика",
	"save_shift": "Ручное сохранение",
}
static var DIALOG_CAPTIONS: Dictionary:
	get:
		return L10n.data(&"desktop_dialogs.DIALOG_CAPTIONS", _DIALOG_CAPTIONS_RU)
var _desktop: DispatchDesktop
var _snake_game: SnakeGame
var _snake_round: Dictionary = {}
var _intercom_status: Label
var _intercom_number: Label
var _intercom_contents: Label
var _ask_number: Button
var _ask_contents: Button
var _dismiss_courier: Button


func _init(desktop: DispatchDesktop) -> void:
	_desktop = desktop


func pause_snake() -> void:
	if is_instance_valid(_snake_game):
		_snake_game.pause_round()


static func wallpaper_texture(id: String) -> Texture2D:
	var filename: String = DispatchDesktop.WALLPAPERS[id][1]
	if not filename.is_empty():
		return load(DispatchDesktop.WALLPAPER_DIR + filename) as Texture2D
	var field := AtlasTexture.new()
	field.atlas = TerminalUI.image("desktop_field")
	field.region = Rect2(20, 20, 760, 560)
	field.filter_clip = true
	return field


func open(kind: String, context: Dictionary) -> void:
	var d := _desktop
	if is_instance_valid(d._scare):
		return
	d._notifications.close_center()
	if kind == "next_night":
		if d.night != null and d.night.summary_ready and not d.night.failed() and d.shop_account.shift < ShopAccount.LAST_CAMPAIGN_SHIFT:
			d.saves.save_automatically()
			d.next_night_requested.emit()
		return
	if kind == "call":
		d.calls.show()
		return
	if kind == "demo_end":
		d.system.show_demo_end()
		return
	if kind == "night_return" and d.night != null and d.night.summary_ready:
		d.system.return_title()
		return
	if d.shutting_down or (kind == "developer" and d._developer_lab == null) \
			or (kind == "save_shift" and not d.developer_settings.is_empty()):
		return
	if kind in DispatchDesktop.SIDE_ACTIVITIES and (d.night == null or d.session.is_ended()):
		return
	if kind == "snake" and d._call_panel.visible:
		return
	if kind == "delivery_intercom" and (not d.night is NightFour or not (d.night as NightFour).intercom_available()):
		return
	if kind in DispatchDesktop.ROOM_VIEWS and kind != "room":
		return
	var kept_focus := d.previous_focus if is_instance_valid(d.modal) else d.get_viewport().gui_get_focus_owner()
	close(false)
	if d.main_popup.visible:
		d.main_popup.hide()
		kept_focus = d.main_button
	d.previous_focus = kept_focus
	d.modal_kind = kind
	d._notifications.set_button_visible(false)
	d.base.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	d.modal = ColorRect.new()
	d.modal.set_meta("case_context", context.get("id", ""))
	d.modal.color = Color(0.012, 0.023, 0.018, 0.76)
	d.modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	d.add_child(d.modal)
	if kind == "developer":
		d.modal.z_index = 21
	else:
		d.move_child(d.modal, d._notifications.get_index())
	if kind in DispatchDesktop.ROOM_VIEWS:
		d.modal.color = Color("#030404")
		d.modal.z_index = 19
		d.room.enter()
		d.taskbar.place_touch_pause()
		if d._guide != null:
			d.briefing.refresh_guide()
		return
	d._modal_center = CenterContainer.new()
	d.modal.add_child(d._modal_center)
	d._modal_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	d._fit_to_safe_rect(d._modal_center)
	var panel := TerminalUI.panel(d._modal_center, "dialog", 8, 12)
	panel.custom_minimum_size.x = 455 if kind != "developer" else 0
	var layout := TerminalUI.column(panel, 9)
	var heading := TerminalUI.panel(layout, "titlebar", 6, 5)
	TerminalUI.label(heading, d.tr(DIALOG_CAPTIONS[kind]), 17, true)
	d.modal_body = TerminalUI.column(layout, 6)
	d.modal_buttons = TerminalUI.row(layout, 8)
	d.modal_buttons.alignment = BoxContainer.ALIGNMENT_END
	match kind:
		"shutdown":
			TerminalUI.label(d.modal_body, d.tr("Shut down this computer?"), 19, true)
			TerminalUI.muted(d.modal_body, d.tr("The current shift will end."))
			TerminalUI.emphasis(d._button(d.modal_buttons, d.tr("Shut Down"), d.system.shutdown, "", "power"), TerminalUI.RED)
			cancel_button().grab_focus()
		"title":
			TerminalUI.muted(d.modal_body, L10n.t("Тестовая смена завершится.") if not d.developer_settings.is_empty() \
				else L10n.t("Смена сохранится. Продолжить можно из главного меню."))
			d._button(d.modal_buttons, d.tr("Return to Title"), d.system.return_title)
			cancel_button().grab_focus()
		"note":
			d._notifications.mark_read("Dispatch", "case/" + str(context.get("id", "")))
			d.forms.note_dialog(context.get("id", ""))
		"assign":
			d._notifications.mark_read("Dispatch", "case/" + str(context.get("id", "")))
			d.forms.assignment_dialog(context)
		"report":
			d._notifications.mark_read("Dispatch", "case/" + str(context.get("id", "")))
			d.forms.report_dialog(context)
		"close_case":
			d.forms.close_case_dialog(context)
		"wallpaper":
			_wallpaper()
		"shop_checkout":
			_shop_checkout()
		"delivery_intercom":
			_delivery_intercom()
		"snake":
			_snake_game = SnakeGame.new()
			_snake_game.initial_round = _snake_round
			_snake_game.eerie_mode = d.personal_inbox != null and d.personal_inbox.is_blue_cat() and not d.personal_inbox.messages.is_empty()
			_snake_game.food_collected.connect(d.audio.play_cue.bind("report_confirmed"))
			_snake_game.whisper_triggered.connect(d.fatigue.play_snake_whisper_cue)
			d.modal_body.add_child(_snake_game)
			d._button(d.modal_buttons, L10n.t("К работе"), close)
		"developer":
			d.developer.open_dialog()
		"save_shift":
			d.saves.build_manual_save_dialog()
	d.briefing.queue_guide_refresh()
	d.taskbar.place_touch_pause()


func close(restore_focus: bool = true) -> void:
	var d := _desktop
	var leaving_room := d.modal_kind in DispatchDesktop.ROOM_VIEWS
	if leaving_room:
		d.room.clear_view()
		d._notifications.show()
	if is_instance_valid(_snake_game):
		_snake_round = _snake_game.snapshot_round()
		_snake_game = null
	if d.modal_kind in DispatchDesktop.SIDE_ACTIVITIES:
		d.audio.stop_activity_loop()
	if is_instance_valid(d.modal):
		d.remove_child(d.modal)
		d.modal.queue_free()
	d.modal = null
	d._modal_center = null
	d.modal_kind = ""
	d.taskbar.place_touch_pause()
	d._notifications.set_button_visible(true)
	d.base.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED if d.rebooting else Control.FOCUS_BEHAVIOR_INHERITED
	if restore_focus and not d.rebooting:
		if is_instance_valid(d.previous_focus) and d.previous_focus.is_visible_in_tree() and not d.previous_focus.is_queued_for_deletion():
			d.previous_focus.grab_focus()
		else:
			d.taskbar.refresh_taskbar(true)
	d.previous_focus = null
	if leaving_room:
		d.room.after_leave()
	d.briefing.queue_guide_refresh()


func cancel_button() -> Button:
	var d := _desktop
	return d._button(d.modal_buttons, d.tr("Cancel"), close)


func _shop_checkout() -> void:
	var d := _desktop
	for group in ShopWindow.GROUP_LABELS:
		var shown := false
		for line in d.shop_account.cart.values():
			var product: Dictionary = ShopAccount.PRODUCTS[line.id]
			if product.group != group:
				continue
			if not shown:
				TerminalUI.status_label(d.modal_body, ShopWindow.group_label(group, d.shop_account.shift, d.session.is_ended()), "Open", 13)
				shown = true
			var target_label: String = product.get("targets", {}).get(line.target, "")
			var caption: String = product.name if target_label.is_empty() else "%s · %s" % [product.name, target_label]
			TerminalUI.wrapped(d.modal_body, "%s ×%d" % [caption, line.quantity], 14)
	var total := d.shop_account.total()
	TerminalUI.status_label(d.modal_body, L10n.t("К оплате: ") + d.shop_account.money(total), "Verified", 18)
	TerminalUI.muted(d.modal_body, L10n.t("Баланс после покупки: ") + d.shop_account.money(d.shop_account.balance - total))
	d.shop_confirmation_error = TerminalUI.status_label(d.modal_body, "", "Urgent")
	d.shop_confirm = d._button(d.modal_buttons, L10n.t("Оформить заказ"), _confirm_shop_order, "", "check", 38)
	TerminalUI.emphasis(d.shop_confirm)
	d.pages.update_shop()
	cancel_button().grab_focus()


func _confirm_shop_order() -> void:
	var d := _desktop
	var numbers := d.shop_account.checkout(d.session.minute)
	if numbers.is_empty():
		d.pages.update_shop()
		return
	close()
	d.shop_view.show_order(numbers[0])
	d.audio.play_event("order_placed")


func _wallpaper() -> void:
	var d := _desktop
	var row := TerminalUI.row(d.modal_body, 12)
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
	var apply := d._button(d.modal_buttons, d.tr("Apply Wallpaper"), _apply_wallpaper.bind(preview))
	TerminalUI.emphasis(apply)
	cancel_button()
	var group := ButtonGroup.new()
	for id: String in DispatchDesktop.WALLPAPERS:
		var choice := d._button(choices, d.tr(DispatchDesktop.WALLPAPERS[id][0]), _preview_wallpaper.bind(id, preview, apply),
			"QueueButton", "", 34)
		choice.toggle_mode = true
		choice.button_group = group
		choice.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if id == d.wallpaper_id:
			choice.set_pressed_no_signal(true)
			choice.grab_focus.call_deferred()
	_preview_wallpaper(d.wallpaper_id, preview, apply)


func _preview_wallpaper(id: String, preview: TextureRect, apply: Button) -> void:
	var d := _desktop
	preview.texture = wallpaper_texture(id)
	preview.set_meta("wallpaper_id", id)
	apply.disabled = id == d.wallpaper_id or preview.texture == null


func _apply_wallpaper(preview: TextureRect) -> void:
	var d := _desktop
	if preview.texture == null:
		return
	d.wallpaper_id = preview.get_meta("wallpaper_id")
	d.wallpaper.texture = preview.texture
	d.wallpaper_changed.emit(d.wallpaper_id)
	close(false)
	d.visible_apps.clear()
	d._activate_app("")


func _delivery_intercom() -> void:
	var d := _desktop
	var fourth := d.night as NightFour
	_intercom_status = TerminalUI.muted(d.modal_body, "")
	var number_row := TerminalUI.row(d.modal_body, 8)
	_ask_number = d._button(number_row, L10n.t("Спросить номер"), _ask_courier.bind("number"), "", "phone", 30)
	_intercom_number = TerminalUI.wrapped(number_row, "", 15, true)
	_intercom_number.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ask_contents = d._button(d.modal_body, L10n.t("Спросить состав заказа"), _ask_courier.bind("contents"), "", "phone", 30)
	_ask_contents.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_intercom_contents = TerminalUI.wrapped(d.modal_body, "", 15)
	_dismiss_courier = d._button(d.modal_buttons, L10n.t("Прогнать"), fourth.dismiss_delivery, "", "", 30)
	TerminalUI.emphasis(_dismiss_courier, TerminalUI.RED)
	d._button(d.modal_buttons, L10n.t("Мои заказы"), _open_orders_from_intercom, "", "cart", 30)
	d._button(d.modal_buttons, L10n.t("К камере"), close, "", "", 30)
	refresh_intercom()
	_ask_number.grab_focus()


func _ask_courier(question: String) -> void:
	var d := _desktop
	var fourth := d.night as NightFour
	if fourth.intercom_available():
		d.audio.play_cue("phone_pickup")
		fourth.ask_intercom(question)


func refresh_intercom() -> void:
	var d := _desktop
	if d.modal_kind != "delivery_intercom":
		return
	var fourth := d.night as NightFour
	var available := fourth.intercom_available()
	_intercom_status.text = L10n.t("Посетитель у входа. Сверь его ответы с заказом в магазине.") if available else L10n.t("Связь с посетителем прервалась.")
	if available and fourth.intercom_refused():
		_intercom_status.text = L10n.t("«Я никуда не уйду. Велели отдать лично в руки». Он остаётся у двери.")
	var number := fourth.intercom_answer("number")
	var contents := fourth.intercom_answer("contents")
	_intercom_number.text = number if not number.is_empty() else "—"
	_intercom_contents.text = contents if not contents.is_empty() else "—"
	_ask_number.disabled = not available or not number.is_empty()
	_ask_contents.disabled = not available or not contents.is_empty()
	_dismiss_courier.disabled = not available or fourth.intercom_refused()


func _open_orders_from_intercom() -> void:
	var d := _desktop
	close(false)
	d.shop_tab = "orders"
	d.open_app("Shop")
