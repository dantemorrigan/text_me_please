class_name DeveloperLab
extends Node

const _TABS_RU := ["Смена", "Сцены", "Заявки", "События", "Оборудование", "Сценарий"]
static var TABS: Array:
	get:
		return L10n.data(&"developer_lab.TABS", _TABS_RU)
const MAX_STEPS := 64
const UNIVERSAL_SHIFT := ShopAccount.LAST_CAMPAIGN_SHIFT
const SANDBOX_PRESET := ["gear/all", "outage/generator", "courier/uniform", "delivery/number", "intercom"]
const _VIEWS_RU := {
	"room": "Каморка", "desk": "Стол сверху", "office_door": "Дверь диспетчерской",
	"break_room": "Стойка припасов", "generator": "Генератор",
}
static var VIEWS: Dictionary:
	get:
		return L10n.data(&"developer_lab.VIEWS", _VIEWS_RU)
const _APPS_RU := {
	"Dispatch": "Диспетчерская", "Crews": "Бригады", "Police Line": "Полиция",
	"Shift Log": "Журнал", "Shop": "Магазин", "Monitoring": "Мониторинг",
}
static var APPS: Dictionary:
	get:
		return L10n.data(&"developer_lab.APPS", _APPS_RU)
const _FATIGUE_RU := {
	"Стук": NightOne.FatigueCue.KNOCK, "Царапанье": NightOne.FatigueCue.SCRATCH,
	"Хлопок": NightOne.FatigueCue.BANG, "Шёпот": NightOne.FatigueCue.WHISPER,
	"Затопление и кит": NightOne.FatigueCue.FLOOD, "Зомби за дверью": NightOne.FatigueCue.ZOMBIE,
}
static var FATIGUE: Dictionary:
	get:
		return L10n.data(&"developer_lab.FATIGUE", _FATIGUE_RU)
var desktop: DispatchDesktop
var queues: Dictionary = {}
var _selected_shift := UNIVERSAL_SHIFT
var _tab := 0
var _automatic := false
var _query := ""
var _timer: Timer
var _body: VBoxContainer
var _scroll: ScrollContainer
var _content: VBoxContainer
var _status: Label
var _actions: Dictionary = {}
var _next_step := 0
var _running := false
var _message := ""


func _ready() -> void:
	queues = desktop.developer_settings.get("queues", {})
	_automatic = desktop.developer_settings.get("automatic", false)
	_timer = Timer.new()
	_timer.one_shot = true
	add_child(_timer)
	_timer.timeout.connect(_run_next)


func fit(bounds: Vector2) -> void:
	_body.custom_minimum_size.x = minf(600.0, bounds.x - 36.0)
	_scroll.custom_minimum_size.y = clampf(bounds.y - 184.0, 96.0, 430.0)


func build(body: VBoxContainer, buttons: HBoxContainer) -> void:
	_body = body
	_selected_shift = clampi(desktop.shop_account.shift, 1, ShopAccount.campaign_length()) if desktop.shop_account != null else UNIVERSAL_SHIFT
	_build_catalog()
	var tabs := OptionButton.new()
	tabs.name = "DeveloperCategory"
	tabs.fit_to_longest_item = false
	for tab: String in TABS:
		tabs.add_item(tab)
	tabs.select(_tab)
	body.add_child(tabs)
	_status = TerminalUI.wrapped(body, "", 13)
	_show_status()
	_content = TerminalUI.scrolling(body)
	_scroll = _content.get_parent()
	_scroll.name = "DeveloperContent"
	tabs.item_selected.connect(func(index: int) -> void:
		_tab = index
		_render()
	)
	desktop._button(buttons, L10n.t("Закрыть"), desktop._close_dialog).grab_focus()
	_render()


func _render() -> void:
	TerminalUI.clear(_content)
	_scroll.set_deferred("scroll_vertical", 0)
	if _tab == 0:
		_build_shift_tab()
	elif _tab == TABS.size() - 1:
		_build_queue()
	else:
		_build_action_list()


func _build_shift_tab() -> void:
	TerminalUI.muted(_content, L10n.t("Выберите любую ночь для теста. Включите «События по расписанию», чтобы проверить обычный ход выбранной ночи."), 13)
	var nights := TerminalUI.row(_content, 4)
	for shift in range(1, ShopAccount.campaign_length() + 1):
		var btn := desktop._button(nights, L10n.t("Ночь %d") % shift, func() -> void:
			_selected_shift = shift
			_render()
		, "TabButton", "", 29)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if shift == _selected_shift:
			TerminalUI.select(btn, "tab")
	var row := TerminalUI.row(_content)
	var label := L10n.t("Перезапустить тестовую смену") if _sandbox() and desktop.shop_account.shift == _selected_shift else L10n.t("Запустить тестовую смену")
	var launch := desktop._button(row, "%s · %s" % [label, L10n.t("Ночь %d") % _selected_shift], _launch, "", "developer")
	launch.name = "DeveloperLaunch"
	var scheduled := CheckBox.new()
	scheduled.text = L10n.t("События по расписанию")
	scheduled.button_pressed = _automatic
	scheduled.toggled.connect(func(value: bool) -> void: _automatic = value)
	_content.add_child(scheduled)
	desktop._developer_clock_tools(_content)


func _launch() -> void:
	desktop.developer_night_requested.emit(_selected_shift, _automatic, queues)


func _build_action_list() -> void:
	var search := LineEdit.new()
	search.placeholder_text = L10n.t("Поиск по названию")
	search.text = _query
	_content.add_child(search)
	var entries := TerminalUI.column(_content, 3)
	_fill_actions(entries, _query)
	search.text_changed.connect(func(query: String) -> void:
		_query = query
		_fill_actions(entries, query)
	)


func _fill_actions(entries: VBoxContainer, query: String) -> void:
	TerminalUI.clear(entries)
	var needle := query.strip_edges().to_lower()
	for id: String in _actions:
		var action: Array = _actions[id]
		if action[0] != _tab or (not needle.is_empty() and not str(action[1]).to_lower().contains(needle)):
			continue
		var row := TerminalUI.row(entries, 4)
		var run := desktop._button(row, action[1], _run_single.bind(id), "", "", 29)
		run.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		run.alignment = HORIZONTAL_ALIGNMENT_LEFT
		run.clip_text = true
		run.tooltip_text = action[1]
		run.disabled = not _sandbox() or _running
		var add := desktop._button(row, "+", _add_step.bind(id), "", "", 29)
		add.custom_minimum_size.x = 38
		add.tooltip_text = L10n.t("Добавить в сценарий")
		add.disabled = _running
	if entries.get_child_count() == 0:
		TerminalUI.muted(entries, L10n.t("Совпадений нет."))


func _add(id: String, tab: int, title: String) -> void:
	_actions[id] = [tab, title]


func _build_catalog() -> void:
	_actions.clear()
	for view: String in VIEWS:
		_add("room/" + view, 1, VIEWS[view])
	_add("room/peephole", 1, L10n.t("Посмотреть в глазок"))
	_add("room/cupboard", 1, L10n.t("Шкафчик припасов"))
	_add("room/coffee", 1, L10n.t("Налив кофе крупным планом"))
	_add("workspace", 1, L10n.t("Рабочий стол"))
	_add("snake", 1, L10n.t("Змейка"))
	_add("notifications", 1, L10n.t("Центр уведомлений"))
	for app: String in APPS:
		_add("app/" + app, 1, APPS[app])
	_add("personal", 1, L10n.t("Личные сообщения"))
	_add("shop/equipment", 1, L10n.t("Магазин · Оборудование"))
	_add("shop/orders", 1, L10n.t("Магазин · Мои заказы"))
	for channel in range(SurveillanceSystem.CHANNELS.size()):
		_add("camera/%d" % channel, 1, L10n.t("Камера %02d") % (channel + 1))
		for state: String in ["offline", "online", "restart"]:
			var caption: String = {"offline": L10n.t("Потеря сигнала"), "online": L10n.t("Вернуть сигнал"), "restart": L10n.t("Перезагрузка")}[state]
			_add("signal/%d/%s" % [channel, state], 3, L10n.t("%s · Камера %02d") % [caption, channel + 1])
	if desktop.night == null:
		return
	var night := desktop.night
	for event: Dictionary in night.incidents():
		_add("case/" + event.id, 2, "%s · %s · %s" % [L10n.t("Звонок") if event.get("phone", false) else L10n.t("Чат"), event.name, event.issue])
		for crew: Dictionary in desktop.session.crews:
			_add("assign/%s/%s" % [event.id, crew.id], 2, L10n.t("Бригада · %s · %s") % [desktop.tr(crew.id), event.name])
		_add("police/" + event.id, 2, L10n.t("Отправить рапорт · ") + str(event.name))
		_add("reject/" + event.id, 2, L10n.t("Закрыть заявку · ") + str(event.name))
	_add("call/connect", 2, L10n.t("Ответить на текущий звонок"))
	_add("call/end", 2, L10n.t("Завершить текущий звонок"))
	_add("case/reminder", 2, L10n.t("Напоминание по ожидающему звонку или чату"))
	_add("boss/debrief", 3, L10n.t("Начальник · заключительный звонок"))
	for index in range(night.briefing().size()):
		_add("boss/%d" % index, 3, L10n.t("Начальник · %s") % night.briefing()[index].label)
	for label: String in FATIGUE:
		_add("vision/%d" % FATIGUE[label], 3, L10n.t("Галлюцинация · ") + label)
	_add("sleep/light", 3, L10n.t("Провал в сон · короткий"))
	_add("sleep/deep", 3, L10n.t("Провал в сон · глубокий"))
	_add("reboot", 3, L10n.t("Перезагрузка терминала"))
	_add("scare/courier", 3, L10n.t("Предпросмотр скримера · курьер"))
	_add("scare/coat", 3, L10n.t("Предпросмотр скримера · человек в плаще"))
	_add("anomaly/camera", 3, L10n.t("Аномалия ОС · тень на камере 02"))
	_add("anomaly/wallpaper", 3, L10n.t("Аномалия ОС · потемнение обоев"))
	_add("anomaly/clock", 3, L10n.t("Аномалия ОС · глитч часов"))
	_add("anomaly/title", 3, L10n.t("Аномалия ОС · глитч заголовка окна"))
	_add("anomaly/snake", 3, L10n.t("Аномалия ОС · Змейка (Синий Кот)"))
	_add("anomaly/blue_cat", 3, L10n.t("Аномалия ОС · Синий кот на камере 03"))
	_add("finish", 3, L10n.t("Завершение смены по текущим результатам"))
	var universal := _sandbox()
	if universal or desktop.shop_account.shift == 1:
		_add("message/johnny", 3, L10n.t("Сообщение Джонни"))
		_add("message/angry", 3, L10n.t("Ответить Джонни «Да»"))
		_add("message/calm", 3, L10n.t("Ответить Джонни «Нет»"))
	if night is NightTwo:
		_add("load/90", 3, L10n.t("Стабильность генератора · нагрузка 90%"))
		_add("outage/generator", 3, L10n.t("Отключение · сбой генератора"))
		_add("outage/queue", 3, L10n.t("Отключение · перегрузка очереди"))
		_add("outage/lock", 3, L10n.t("Отключение · защита замка"))
		_add("power/restore", 3, L10n.t("Восстановить питание"))
		_add("door/0", 3, L10n.t("Переключить электрозамок · наружная дверь"))
		_add("door/1", 3, L10n.t("Переключить электрозамок · дверь диспетчерской"))
	if night is NightTwo and (universal or not night is NightThree):
		_add("visitor/stranger", 3, L10n.t("Незнакомец у наружной двери"))
		_add("visitor/sleeper", 3, L10n.t("Спящий человек в коридоре"))
		_add("message/photo", 3, L10n.t("Анонимное вложение"))
	if night is NightThree:
		_add("visitor/silhouette", 3, L10n.t("Стук и силуэт в глазке"))
		_add("visitor/stairs", 3, L10n.t("Движение на лестнице · предупреждение камеры 03"))
		_add("courier/uniform", 3, L10n.t("Ложный курьер"))
		_add("intruder/courier", 3, L10n.t("Попытка взлома · курьер уже в коридоре"))
		_add("intruder/coat", 3, L10n.t("Попытка взлома · человек в плаще уже в коридоре"))
		_add("death/courier", 3, L10n.t("Гибель диспетчера · курьер"))
		_add("death/coat", 3, L10n.t("Гибель диспетчера · человек в плаще"))
	if night is NightThree and (universal or not night is NightFour):
		_add("message/cat", 3, L10n.t("Следующее сообщение Мистера Синего Кота"))
	if night is NightFour:
		_add("courier/coat", 3, L10n.t("Ложный курьер в плаще"))
		_add("message/final", 3, L10n.t("Финальное сообщение Мистера Синего Кота"))
		_add("intercom", 1, L10n.t("Домофон"))
	_add("delivery/exact", 3, L10n.t("Настоящая доставка · верные данные"))
	if night is NightFour:
		_add("delivery/number", 3, L10n.t("Настоящая доставка · неверный номер"))
		_add("delivery/contents", 3, L10n.t("Настоящая доставка · неверный состав"))
	_add("time/1", 3, L10n.t("Промотать 1 игровую минуту"))
	_add("time/15", 3, L10n.t("Промотать 15 игровых минут"))
	_add("time/30", 3, L10n.t("Промотать 30 игровых минут"))
	_add("gear/all", 4, L10n.t("Установить весь комплект"))
	for id: String in ShopAccount.PRODUCTS:
		var item: Dictionary = ShopAccount.PRODUCTS[id]
		if item.group == "equipment":
			var targets: Dictionary = item.get("targets", {"": ""})
			for target: String in targets:
				var title: String = item.name
				if not target.is_empty():
					title += " · " + targets[target]
				_add("gear/%s/%s" % [id, target], 4, title)
		else:
			_add("stock/" + id, 4, L10n.t("Пополнить · ") + item.name)
	_add("stock/all", 4, L10n.t("Пополнить все запасы"))
	_add("stock/empty", 4, L10n.t("Израсходовать все запасы"))
	_add("money", 4, L10n.t("Пополнить баланс на $100"))
	_add("needs/full", 4, L10n.t("Восстановить бодрость, сытость и жажду"))
	_add("needs/low", 4, L10n.t("Снизить бодрость, сытость и жажду до 25%"))


func _sandbox() -> bool:
	return not desktop.developer_settings.is_empty()


func _steps() -> Array:
	var key := "sandbox"
	if not queues.has(key):
		queues[key] = []
	return queues[key]


func _show_status() -> void:
	if not is_instance_valid(_status) or not _status.is_inside_tree():
		return
	if not _message.is_empty():
		_status.text = _message
	elif _sandbox():
		var mode := L10n.t("по расписанию") if desktop.night.automatic_story else L10n.t("ручной запуск событий")
		_status.text = L10n.t("Тестовая смена · %s") % mode
	else:
		_status.text = L10n.t("Запустите тестовую смену, чтобы воспроизводить сцены и события.")


func _report(message: String) -> void:
	_message = message
	_show_status()


func _add_step(id: String) -> void:
	var steps := _steps()
	if steps.size() >= MAX_STEPS:
		_report(L10n.t("Достигнут предел в %d шагов.") % MAX_STEPS)
		return
	steps.append({"id": id, "delay": 0.0 if steps.is_empty() else 2.0})
	_report(L10n.t("Добавлено в сценарий (%d шагов) · %s") % [steps.size(), _actions[id][1]])


func _build_queue() -> void:
	var transport := TerminalUI.row(_content, 4)
	var play := desktop._button(transport, L10n.t("Запустить"), _play)
	var next := desktop._button(transport, L10n.t("Шаг"), _step)
	var stop := desktop._button(transport, L10n.t("Стоп"), _stop)
	var rewind := desktop._button(transport, L10n.t("К началу"), _rewind)
	play.name = "DeveloperPlaySequence"
	next.name = "DeveloperStepSequence"
	play.disabled = not _sandbox() or _running or _steps().is_empty()
	next.disabled = play.disabled or _next_step >= _steps().size()
	stop.disabled = not _running
	rewind.disabled = _running or _next_step == 0
	var edit := TerminalUI.row(_content, 4)
	var preset := desktop._button(edit, L10n.t("Добавить пример"), _append_preset)
	var clear := desktop._button(edit, L10n.t("Очистить"), _clear_sequence)
	preset.disabled = _running
	clear.disabled = _running or _steps().is_empty()
	TerminalUI.muted(_content, L10n.t("Секунды перед каждым шагом. «Шаг» выполняет его сразу. Для повторения одноразовых событий запустите ночь с начала."), 13)
	for index in range(_steps().size()):
		var step: Dictionary = _steps()[index]
		var row := TerminalUI.row(_content, 3)
		var label := TerminalUI.label(row, "%d. %s" % [index + 1, _actions.get(step.id, [0, step.id])[1]], 13)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		label.tooltip_text = label.text
		if index == _next_step:
			label.modulate = TerminalUI.GREEN
		var delay := SpinBox.new()
		delay.min_value = 0
		delay.max_value = 120
		delay.step = 0.5
		delay.suffix = L10n.t("с")
		delay.value = step.delay
		delay.editable = not _running
		row.add_child(delay)
		delay.value_changed.connect(func(value: float) -> void: step.delay = value)
		desktop._button(row, "↑", _move_step.bind(index, -1), "", "", 27).disabled = _running or index == 0
		desktop._button(row, "↓", _move_step.bind(index, 1), "", "", 27).disabled = _running or index + 1 == _steps().size()
		desktop._button(row, "×", _remove_step.bind(index), "", "", 27).disabled = _running


func _append_preset() -> void:
	for id: String in SANDBOX_PRESET:
		_add_step(id)
	_render()


func _clear_sequence() -> void:
	_steps().clear()
	_rewind()


func _move_step(index: int, direction: int) -> void:
	var steps := _steps()
	var step: Dictionary = steps.pop_at(index)
	steps.insert(index + direction, step)
	_rewind()


func _remove_step(index: int) -> void:
	_steps().remove_at(index)
	_rewind()


func _rewind() -> void:
	_next_step = 0
	_report("")
	_render()


func _play() -> void:
	if not _sandbox() or _running or _steps().is_empty():
		return
	if _next_step >= _steps().size():
		_next_step = 0
	_running = true
	desktop._close_dialog(false)
	_schedule_next()


func _stop() -> void:
	_timer.stop()
	_running = false
	_report(L10n.t("Сценарий остановлен перед шагом %d.") % (_next_step + 1))
	_render()


func _schedule_next() -> void:
	if _next_step >= _steps().size():
		_running = false
		_report(L10n.t("Сценарий выполнен."))
		_refresh_queue()
	else:
		_timer.start(maxf(0.01, float(_steps()[_next_step].delay)))


func _refresh_queue() -> void:
	if desktop.modal_kind == "developer" and _tab == TABS.size() - 1:
		_render()


func _run_next() -> void:
	if desktop.modal_kind == "developer":
		_timer.start(0.25)
		return
	if not _execute_step():
		_running = false
		_refresh_queue()
	elif _running:
		_schedule_next()


func _step() -> void:
	if _sandbox() and not _running:
		_execute_step()
		_refresh_queue()


func _execute_step() -> bool:
	var steps := _steps()
	if _next_step >= steps.size():
		return false
	var id: String = steps[_next_step].id
	var error := _perform(id)
	if not error.is_empty():
		_report(L10n.t("Шаг %d · %s") % [_next_step + 1, error])
		return false
	_next_step += 1
	_report(L10n.t("Выполнено %d из %d шагов.") % [_next_step, steps.size()])
	return true


func _run_single(id: String) -> void:
	if not _sandbox() or _running:
		return
	var error := _perform(id)
	_report(error if not error.is_empty() else L10n.t("Выполнено · ") + str(_actions[id][1]))


func _perform(id: String) -> String:
	var session := desktop.session
	var night := desktop.night
	if not _sandbox() or not _actions.has(id) or night == null or session.is_ended():
		return L10n.t("Действие недоступно в этой смене. Запустите тестовую ночь с начала.")
	if desktop.rebooting or desktop.shutting_down or is_instance_valid(desktop._scare):
		return L10n.t("Дождитесь завершения текущей сцены.")
	if desktop.modal_kind == "developer":
		desktop._close_dialog(false)
	var pieces := id.split("/")
	var value: String = pieces[1] if pieces.size() > 1 else ""
	var power := night as NightTwo
	var visitors := night as NightThree
	var fourth := night as NightFour
	var shop := desktop.shop_account
	var system := desktop.surveillance
	var inbox := desktop.personal_inbox
	var now := session.minute
	match pieces[0]:
		"room":
			return _show_room(value)
		"workspace", "app", "personal", "shop", "camera", "snake", "notifications", "intercom":
			return _show_desktop(id, value, fourth)
		"case":
			if value == "reminder":
				session.advance_minutes(DispatchSession.CALL_REMINDER_MINUTES if not session.call.is_empty() else NightOne.ROUTINE_CHAT_REMINDER)
				return ""
			for event: Dictionary in night.incidents():
				if event.id == value and not night.developer_offer(event):
					return L10n.t("Заявка уже поступила или телефонная линия занята.")
		"assign", "police", "reject":
			var crew_id := pieces[2] if pieces.size() > 2 else ""
			return _case_action(pieces[0], value, crew_id)
		"call":
			if session.call.is_empty():
				return L10n.t("Телефонная линия свободна.")
			if value == "connect":
				session.connect_call()
			elif session.call.status == "Ringing":
				session.decline_call()
			else:
				session.end_call()
		"boss":
			if not session.call.is_empty():
				return L10n.t("Телефонная линия занята.")
			night.developer_briefing(value.to_int(), value == "debrief")
		"vision":
			var cue: NightOne.FatigueCue = value.to_int() as NightOne.FatigueCue
			if cue == NightOne.FatigueCue.FLOOD and desktop.modal_kind in DispatchDesktop.ROOM_VIEWS:
				desktop._close_dialog(false)
			if not desktop._can_show_fatigue_vision(cue):
				return L10n.t("Дождитесь, пока текущий эффект закончится, или отойдите от глазка.")
			desktop._play_misperception(cue)
		"sleep":
			if desktop._microsleep or desktop._fatigue_vision.active():
				return L10n.t("Эффект уже идёт.")
			desktop._doze(value == "deep")
		"reboot":
			desktop._reboot_terminal()
		"scare":
			desktop._show_attacker(value, true, true)
		"anomaly":
			if desktop.modal_kind == "developer":
				desktop._close_dialog(false)
			desktop.fatigue.trigger_anomaly(value)
		"finish":
			session.finish_shift()
		"message":
			return _personal_message(value, inbox)
		"load":
			if power.outage:
				return L10n.t("Сначала восстановите питание.")
			power.developer_set_generator_load(value.to_int())
		"outage":
			if power.outage:
				return L10n.t("Питание уже отключено.")
			power._start_outage(value)
		"power":
			if not power.outage:
				return L10n.t("Электричество уже работает.")
			power._restore_power()
		"signal":
			var index := value.to_int()
			if pieces[2] == "restart":
				if power != null and not power.can_restart_camera():
					return L10n.t("У камеры нет питания.")
				desktop._restart_camera(index)
			else:
				system.set_online(index, pieces[2] == "online")
		"door":
			var index := value.to_int()
			if not system.can_control_door(index):
				return L10n.t("Управление дверью недоступно.")
			var before := system.door_state(index)
			system.toggle_lock(index)
			if system.door_state(index) == before:
				return L10n.t("Закройте дверь и дождитесь охлаждения замка.")
		"visitor":
			match value:
				"stranger": power._start_stranger(now)
				"sleeper": power._start_sleeper(now)
				"silhouette": visitors._start_silhouette()
				"stairs": visitors._stairs_warning()
		"courier", "delivery", "intruder", "death":
			return _visitor_action(pieces[0], value, visitors, fourth)
		"time":
			session.advance_minutes(value.to_int())
		"gear":
			if value == "all":
				for target: String in ShopAccount.PRODUCTS.camera.targets:
					shop.install_for_developer("camera", target, now)
				for id_to_install: String in ["machine", "cooler", "lock", "generator"]:
					shop.install_for_developer(id_to_install, {"lock": "office", "generator": "doors"}.get(id_to_install, ""), now)
			else:
				shop.install_for_developer(value, pieces[2], now)
		"stock":
			for item: String in shop.inventory:
				if value in ["all", "empty", item]:
					shop.inventory[item] = 0 if value == "empty" else 3
			if value == "empty":
				shop.local_loaded = {"coffee": 0, "water": 0}
			shop.changed.emit()
		"money":
			shop.balance += 10000
			shop.changed.emit()
		"needs":
			for need: String in night.stamina:
				night.stamina[need] = 25.0 if value == "low" else 100.0
			night._update_supply_warnings()
			night.presentation_changed.emit()
	return ""


func _show_room(view: String) -> String:
	var destination := view
	if view == "peephole":
		destination = "office_door"
	elif view in ["cupboard", "coffee"]:
		destination = "break_room"
	if not desktop.modal_kind in DispatchDesktop.ROOM_VIEWS:
		desktop._open_dialog("room", {})
	if destination != "room":
		desktop._move_in_room(destination)
	elif desktop.modal_kind != "room":
		desktop._move_in_room("room")
	match view:
		"peephole":
			var door := desktop._office_view
			if not door.looking:
				door._toggle_look()
		"cupboard":
			desktop._room_activity._open_cupboard()
		"coffee":
			var local := desktop.shop_account.equipment_status("machine") == "installed"
			desktop._room_activity._approach_coffee(local)
	return ""


func _show_desktop(id: String, value: String, fourth: NightFour) -> String:
	if id == "intercom" and not fourth.intercom_available():
		return L10n.t("Домофон недоступен. Проверьте питание и наличие посетителя.")
	if id == "snake" and desktop._call_panel.visible:
		return L10n.t("Сверните окно звонка, чтобы открыть игру.")
	desktop._close_dialog(false)
	match id.get_slice("/", 0):
		"workspace":
			desktop._show_workspace()
		"personal":
			desktop.apps.show_personal()
			desktop.open_app("Dispatch")
		"shop":
			desktop.shop_tab = value
			desktop.open_app("Shop")
			desktop.shop_view._switch_tab(value)
		"camera":
			desktop.surveillance.select(value.to_int())
			desktop.open_app("Cameras")
		"app":
			desktop.open_app(value)
		"snake":
			desktop._open_dialog("snake", {})
		"intercom":
			desktop._open_dialog("delivery_intercom", {})
		"notifications":
			if not desktop._notifications.center_is_open():
				desktop._notifications._toggle_center()
	return ""


func _personal_message(value: String, inbox: PersonalInbox) -> String:
	var before := inbox.messages.size()
	match value:
		"johnny": inbox.offer(true)
		"angry", "calm": inbox.answer(value == "angry")
		"photo": inbox.offer_crash_photo(true)
		"cat": inbox.update_blue_cat(true)
		"final": inbox.offer_final_blue_cat_message()
	return L10n.t("Сообщение уже показано или ожидается ответ.") if before == inbox.messages.size() else ""


func _case_action(action: String, source: String, crew_id: String) -> String:
	var session := desktop.session
	var id: String = session.incoming.get(source, {}).get("case_id", "")
	var record := session.case_by_id(id)
	if record.is_empty():
		return L10n.t("Сначала запустите заявку.")
	match action:
		"assign":
			var refusal := session.crew_assignment_refusal(id, crew_id)
			if not session.assign_crew(id, crew_id):
				return refusal if not refusal.is_empty() else L10n.t("Назначение недоступно. Проверьте статус заявки и бригады.")
		"police":
			var priority := "Urgent" if record.get("priority") == "urgent" else "Routine"
			if not session.send_police_report(record.address_id, desktop._referral_reason(id), priority, id):
				return L10n.t("Рапорт недоступен. Проверьте состояние линии и заявки.")
		"reject":
			if record.status == "Closed" or not record.crew.is_empty():
				return L10n.t("Заявка уже закрыта или назначена бригаде.")
			session.close_case(id)
	return ""


func _visitor_action(kind: String, value: String, visitors: NightThree, fourth: NightFour) -> String:
	var session := desktop.session
	var shop := desktop.shop_account
	if kind == "death":
		visitors.attacker_outfit = value
		visitors._die()
		return ""
	if kind == "intruder":
		if visitors.intruder_in_corridor():
			return L10n.t("В коридоре уже есть посетитель.")
		if fourth != null and fourth.delivery_at_entrance() and not visitors.courier_at_door():
			fourth._send_real_delivery_away()
		visitors._enter_corridor()
		visitors.attacker_outfit = value
		return ""
	if (visitors != null and (visitors.courier_at_door() or visitors.intruder_in_corridor())) \
			or not shop.entrance_order().is_empty():
		return L10n.t("Вход занят. Сначала разберитесь с текущим посетителем.")
	if kind == "courier":
		visitors._start_courier(session.minute, value)
	else:
		shop.developer_delivery(session.minute)
		if fourth != null:
			fourth._update_real_delivery(session.minute, value)
	return ""
