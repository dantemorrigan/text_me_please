extends RefCounted
## Story nights on the desktop: creating the right night, the briefing tip bar, the demo steps
## and the tutorial pointer. A new night only needs a line in _story_night().


var _desktop: DispatchDesktop
var _night_tip: PanelContainer
var _night_tip_text: Label
var _continue_brief: Button
var _skip_brief: Button
var _guide_refresh_queued := false
var _shop_intro_step := 0

const SHOP_INTRO_STEPS := [
	{"target": "shop/supplies", "tip": "В «Расходниках» еда и напитки. Сумма рядом с корзиной — деньги, которые у тебя есть."},
	{"target": "shop/equipment", "tip": "В «Оборудовании» — камеры, замки, кофемашина, кулер и резервный генератор. У части позиций можно выбрать место установки."},
	{"target": "shop/cart", "tip": "В корзине меняешь количество и видишь итог. Деньги спишутся после подтверждения заказа."},
]


func _init(desktop: DispatchDesktop) -> void:
	_desktop = desktop


## Creates, wires and adds the night of the current shift. Called only for story play.
func create_night(restoring: bool) -> void:
	var d := _desktop
	var session := d.session
	var shop := d.shop_account
	var inbox := d.personal_inbox
	d._guide = DispatchGuide.new()
	d.add_child(d._guide)
	d._guide.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var night: NightOne
	if shop.shift >= 2:
		var second := _story_night(shop.shift)
		second.johnny_angry = d.johnny_angry
		second.lock_load_changed.connect(d.taskbar.update_line_status)
		if second is NightFour:
			(second as NightFour).final_message_due.connect(inbox.offer_final_blue_cat_message)
			(second as NightFour).intercom_changed.connect(d.dialogs.refresh_intercom)
		if second is NightFive:
			(second as NightFive).blue_cat_n5_due.connect(inbox.offer_night_five_blue_cat)
		if second is CustomNight:
			(second as CustomNight).custom_personal_due.connect(inbox.offer_custom_message)
		night = second
		session.date = "01/%02d/1999" % (16 + shop.shift)
		d.night = night
		d.room.bind_night(second)
	else:
		night = NightOne.new()
		night.debrief_blocked = _debrief_blocked
		d.night = night
	night.carried_cases = d.carried_cases
	night.automatic_story = d.developer_settings.get("automatic", true)
	night.session = session
	night.shop = shop
	night.surveillance = d.surveillance
	night.clock = d.clock_timer
	night.can_show_vision = d.fatigue.can_show_vision
	d.apps.night = night
	d.add_child(night)
	d.taskbar.apply_unlocks()
	if restoring:
		night.restore(d.loaded_shift.night)
	night.presentation_changed.connect(refresh_night)
	night.doze.connect(d.fatigue.doze)
	night.misperception.connect(d.fatigue.play_misperception)
	night.supply_warning.connect(d.notices.post_supply_warning)
	night.supply_used.connect(d.audio.play_supply_sound)
	if night is NightTwo:
		night.personal_message_due.connect(inbox.offer_crash_photo)
	else:
		night.personal_message_due.connect(inbox.offer)
	session.changed.connect(refresh_night)
	shop.changed.connect(refresh_night)


## The night class for a story shift from 2 upward; unlisted shifts play as NightTwo.
static func _story_night(shift: int) -> NightTwo:
	match shift:
		3: return NightThree.new()
		4: return NightFour.new()
		5: return NightFive.new()
	if shift >= 6:
		var custom := CustomNight.new()
		custom.shift_number = shift
		return custom
	return NightTwo.new()


func _debrief_blocked() -> bool:
	return _desktop.system.reboot_recovery or _desktop.personal_inbox.reboot_pending()


func build_tip(layout: Control) -> void:
	var d := _desktop
	_night_tip = TerminalUI.panel(layout, "section_header", 6, 4)
	_night_tip.custom_minimum_size.y = 38
	var tip_row := TerminalUI.row(_night_tip, 8)
	_night_tip_text = TerminalUI.label(tip_row, "", 13)
	_night_tip_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_night_tip_text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_night_tip_text.clip_text = true
	_night_tip_text.add_theme_color_override("font_color", TerminalUI.AMBER)
	_continue_brief = d._button(tip_row, L10n.t("Дальше"), continue_demo)
	TerminalUI.emphasis(_continue_brief)
	_skip_brief = d._button(tip_row, L10n.t("Пропустить обучение"), finish_briefing)
	_night_tip.hide()


## Refreshes the tutorial pointer once at the end of the frame, however many changes asked for it.
func queue_guide_refresh() -> void:
	if _desktop._guide == null or _guide_refresh_queued:
		return
	_guide_refresh_queued = true
	_flush_guide_refresh.call_deferred()


func _flush_guide_refresh() -> void:
	_guide_refresh_queued = false
	refresh_guide()


func show_brief_app(app: String) -> void:
	var d := _desktop
	d.night.demo_viewed = true
	d.calls.hide()
	if app.is_empty():
		d._activate_app("")
	else:
		d.open_app(app)


func finish_briefing() -> void:
	var d := _desktop
	d.night.skip_briefing()
	d.open_app("Dispatch")


func resume_briefing() -> void:
	var d := _desktop
	if d.night == null or not d.night.resume_briefing():
		return
	d.main_popup.hide()
	d.calls.show()
	queue_guide_refresh()


func continue_demo() -> void:
	var d := _desktop
	var chapter := d.night.brief_demo()
	if chapter.is_empty():
		return
	if d.active_app != chapter.app:
		show_brief_app(chapter.app)
		return
	var tip: Dictionary = chapter.steps[d.night.demo_step]
	if tip.has("action") and not _demo_action_done(tip.action):
		return
	var previous := d.night.brief_step
	d.night.next_demo_step()
	if d.night.brief_step != previous:
		d.calls.show()


func _demo_action_done(action: String) -> bool:
	var d := _desktop
	match action:
		"select_plumber":
			return d.apps.selected_crew == "Plumbing 01"
		"select_camera_02":
			return d.surveillance.selected == 1
		"select_camera_01":
			return d.surveillance.selected == 0
		"lock_street":
			return d.surveillance.door_state(0) == SurveillanceSystem.Door.LOCKED
		"show_equipment":
			return is_instance_valid(d.shop_view) and d.shop_view.tab == "equipment"
		"show_orders":
			return is_instance_valid(d.shop_view) and d.shop_view.tab == "orders"
	return false


func _complete_demo_action(chapter_index: int, step_index: int) -> void:
	var d := _desktop
	if (d.night.brief_step != chapter_index or d.night.demo_step != step_index
			or d._call_panel.visible or is_instance_valid(d.modal)):
		return
	var chapter := d.night.brief_demo()
	if not chapter.is_empty() and d.active_app == chapter.app:
		continue_demo()


func refresh_night() -> void:
	var d := _desktop
	if is_instance_valid(d._room_activity) and d._room_activity.generator_practice and not d.room.generator_practice_active():
		d._room_activity.finish_practice()
	if d.night is NightTwo:
		d.room.refresh_power()
		d.taskbar.update_line_status()
	d._stand_button.disabled = d.session.is_ended()
	d.taskbar.refresh_needs()
	d.room.refresh_status()
	d.room.update_door_alarm()
	d.fatigue.maybe_trigger_os_anomaly()
	var chapter := d.night.brief_demo()
	var demo := not chapter.is_empty()
	var briefing_active := d.night.is_briefing_active()
	var third := d.night as NightThree
	var at_office_door := third != null and third.intruder_in_corridor()
	var knocked := third != null and third.silhouette == NightThree.Silhouette.WAITING and not d.session.is_ended()
	_continue_brief.visible = demo
	_skip_brief.visible = demo or briefing_active
	var alert := ""
	if demo:
		var tip: Dictionary = chapter.steps[d.night.demo_step]
		var here: bool = d.active_app == chapter.app
		alert = L10n.t("Инструктаж · %s · %d/%d") % [chapter.label, d.night.demo_step + 1, chapter.steps.size()]
		_continue_brief.text = L10n.t("Дальше") if here else L10n.t("К упражнению")
		_continue_brief.disabled = here and tip.has("action") and not _demo_action_done(tip.action)
		if here and tip.has("action") and not _continue_brief.disabled:
			_complete_demo_action.call_deferred(d.night.brief_step, d.night.demo_step)
	elif briefing_active:
		alert = "%s · %d/%d" % [L10n.t("Инструктаж"), d.night.brief_step + 1, d.night.briefing().size()]
	elif not d.session.is_ended() and not (d.night is NightTwo and (d.night as NightTwo).outage) and d.session.minute >= NightOne.SUPPLIES_MINUTE and d.night.stamina.values().min() < 46.0:
		alert = L10n.t("Тяжелеют веки. Встань из-за стола и подойди к запасам.")
		if d.night.stamina.awake >= 46.0:
			alert = L10n.t("Встань из-за стола, чтобы попить воды или перекусить.")
	# A dead camera channel is shown on the Cameras badge and its feed, not nagged in every window.
	if knocked:
		alert = L10n.t("Стук в дверь диспетчерской.")
	var power_out := d.night is NightTwo and (d.night as NightTwo).outage
	var attention: bool = knocked or power_out or d.night.stamina.values().min() < 47.0
	TerminalUI.emphasis(d._stand_button, TerminalUI.RED if at_office_door else (TerminalUI.AMBER if attention else TerminalUI.INK))
	_night_tip.visible = not at_office_door and (knocked or (not alert.is_empty() and not (d.active_app == "Dispatch" and d.apps.showing_personal)))
	_night_tip_text.text = alert
	queue_guide_refresh()


func refresh_guide() -> void:
	var d := _desktop
	# The open system menu sits where the hints point (taskbar, lower desktop icons): the pointer
	# would cover its bottom items, so it waits until the menu closes.
	var menu_open := is_instance_valid(d.main_popup) and d.main_popup.visible
	if d.shutting_down or d.night == null or d._notifications.center_is_open() or menu_open:
		d._guide.point_to(null)
		return
	var cat_source: Dictionary = d.session.incoming.get(NightOne.CAT, {})
	var case_id: String = cat_source.get("case_id", "")
	if is_instance_valid(d.modal):
		d._guide.point_to(null)
		match d.modal_kind:
			"room":
				if d.night is NightTwo and (d.night as NightTwo).outage and (d.night as NightTwo).recovery_at == -1:
					d._guide.point_to(guide_target(d.modal, "room/generator"), L10n.t("Спустись к генератору, чтобы восстановить питание."))
				elif d.room.generator_practice_active():
					d._guide.point_to(guide_target(d.modal, "room/generator"), L10n.t("Нажми на лестницу, чтобы спуститься к генератору."))
			"generator":
				if d._room_activity.generator_practice and not d._room_activity.practice_load_reset:
					d._guide.point_to(guide_target(d.modal, "generator/reset"), L10n.t("Сбрось нагрузку на учебной панели."))
			"note":
				if not case_id.is_empty() and d.modal.get_meta("case_context", "") == case_id:
					d._guide.point_to(guide_target(d.modal, "save_note"), L10n.t("Выбери причину вызова из списка и сохрани заметку."))
			"assign":
				if not case_id.is_empty() and d.modal.get_meta("case_context", "") == case_id:
					var picker := guide_target(d.modal, "crew_picker") as OptionButton
					if picker != null and not picker.disabled and picker.get_selected_metadata() != "Plumbing 01":
						d._guide.point_to(picker, L10n.t("Открой список и выбери бригаду сантехников."))
					else:
						d._guide.point_to(guide_target(d.modal, "send_crew"), L10n.t("Отправь бригаду на адрес."))
		return
	if d.night.is_boss_call() and (not d.night is NightTwo or d.session.call.tag == NightOne.INTRO):
		if d.session.call.status == "Ringing" and d.session.call.direction == "Incoming":
			d._guide.point_to(d._notifications.answer_button, L10n.t("Прими звонок начальника."))
		elif d._call_panel.visible:
			var action := guide_target(d._call_panel, "boss") as Button
			if action != null:
				d._guide.point_to(action, action.get_meta("guide_caption"))
		else:
			var chapter := d.night.brief_demo()
			if chapter.is_empty():
				d._guide.point_to(d.call_button, L10n.t("Открой звонок начальника."))
			elif d.active_app != chapter.app:
				d._guide.point_to(_continue_brief, L10n.t("Вернись в «%s», чтобы продолжить.") % chapter.label)
			else:
				var tip: Dictionary = chapter.steps[d.night.demo_step]
				var root := d.base if str(tip.target).begins_with("desktop/") else d.page
				var counter := d.tr("%s · step %d of %d") % [chapter.label, d.night.demo_step + 1, chapter.steps.size()]
				var target := guide_target(root, tip.target)
				if target == null:
					# The thing the tip talks about is not on screen (e.g. no product with a choice):
					# keep the bubble, anchored to the briefing bar, so the step never goes silent.
					target = _continue_brief
				# A tip about hovering has a "touch_tip" twin for phones (TouchUI).
				var text: String = tip.get("touch_tip", tip.tip) if TouchUI.active() else tip.tip
				if tip.has("action"):
					d._guide.point_to(target, text, Callable(), counter,
						d.tr("Do it, and the briefing moves on by itself."))
				else:
					d._guide.point_to(target, text, continue_demo, counter)
		return
	d._guide.point_to(null)
	if d.session.is_ended() and d.shop_account != null and d.shop_account.shift == 1 and d.active_app == "Shop":
		if _shop_intro_step < SHOP_INTRO_STEPS.size():
			var step: Dictionary = SHOP_INTRO_STEPS[_shop_intro_step]
			var target := guide_target(d.page, step.target)
			if target != null:
				var counter := d.tr("%s · step %d of %d") % [d.tr("Shop"), _shop_intro_step + 1, SHOP_INTRO_STEPS.size()]
				d._guide.point_to(target, L10n.t(step.tip), _advance_shop_intro, counter)
		return
	if d.night is NightTwo and (d.night as NightTwo).outage and (d.night as NightTwo).recovery_at == -1:
		d._guide.point_to(d._stand_button, L10n.t("Встань из-за стола и спустись к генератору."))
		return
	if cat_source.is_empty() or d.night.outcomes.has(NightOne.CAT) or d.session.is_ended():
		return
	if d.session.minute >= NightOne.CAT_GUIDE_END_MINUTE and d.apps.selected_case != case_id:
		return
	var record := d.session.case_by_id(case_id)
	if record.get("status", "") == "Closed":
		return
	var crew_id: String = record.get("crew", "")
	if not crew_id.is_empty():
		if not d.night.crew_updates(crew_id, case_id).is_empty():
			if d.active_app == "Dispatch" and d.apps.selected_case == case_id:
				d._guide.point_to(guide_target(d.page, "crew_chat"), L10n.t("Открой чат бригады, чтобы передать ответы Лены."))
			elif d.active_app == "Crews" and d.apps.selected_crew == crew_id:
				d._guide.point_to(guide_target(d.page, "crew/forward"), L10n.t("Передай бригаде то, что узнал у Лены."))
		return
	if d.active_app != "Dispatch":
		d._guide.point_to(guide_target(d.task_buttons, "dispatch"), L10n.t("Вернись в диспетчерскую к заявке Лены."))
	elif d.apps.showing_personal:
		d._guide.point_to(guide_target(d.page, "dispatch/work"), L10n.t("Открой вкладку «Заявки»."))
	elif d.apps.selected_case != case_id:
		d._guide.point_to(guide_target(d.page, "case/" + case_id), L10n.t("Открой заявку о кошке."))
	else:
		var question := guide_target(d.page, "question/looks")
		if question == null:
			question = guide_target(d.page, "question/stay")
		if question != null:
			d._guide.point_to(question, L10n.t("Можно уточнить детали у Лены перед выездом."))
		else:
			d._guide.point_to(guide_target(d.page, "assign"), L10n.t("Отправь сантехников на вызов."))


func _advance_shop_intro() -> void:
	_shop_intro_step += 1
	queue_guide_refresh()


func guide_target(parent: Node, key: String) -> Control:
	for item: Control in parent.find_children("*", "Control", true, false):
		if item.get_meta("guide_target", "") == key and item.is_visible_in_tree():
			if item is BaseButton and item.disabled:
				continue
			return item
	return null
