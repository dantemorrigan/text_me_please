class_name DispatchApps
extends RefCounted

signal request_modal(kind: String, context: Dictionary)
signal open_application(app: String)
signal rendered(page: Control)
signal channel_opened(app: String, target: String)

var session: DispatchSession
var night: NightOne
var notifications: DispatchNotifications
var replies: DispatchReplies
var personal_inbox: PersonalInbox
const _EMOTES_RU := {
	":smile:": [preload("res://assets/terminal/emotes/smile.png"), "Улыбка"],
	":sad:": [preload("res://assets/terminal/emotes/sad.png"), "Грусть"],
	":cry:": [preload("res://assets/terminal/emotes/cry.png"), "Плач"],
}
static var EMOTES: Dictionary:
	get:
		return L10n.data(&"dispatch_apps.EMOTES", _EMOTES_RU)
const PERSONAL_MESSAGE_WIDTH := 344.0
const POLICE_ACCENT := Color("#6cb6ff")
const POLICE_PANEL_BG := Color("#101b27")
const POLICE_PANEL_BORDER := Color("#2e5073")
const POLICE_HEADER_BG := Color("#172c42")
const POLICE_WELL_BG := Color("#0b131d")
const POLICE_MSG_DESK_BG := Color("#122438")
const POLICE_MSG_DISPATCHER_BG := Color("#10211d")
const POLICE_TEXT := Color("#dceaf7")
const CALLER_AVATARS := {
	"feminine": preload("res://assets/terminal/icons/caller_feminine_24.png"),
	"masculine": preload("res://assets/terminal/icons/caller_masculine_24.png"),
	"neutral": preload("res://assets/terminal/icons/caller_neutral_24.png"),
}
var selected_case := ""
var transcript_case := ""
var showing_personal := false
var selected_crew := "Electric 01"
var selected_address := ""
var log_filter := "All"
var selected_log: Dictionary = {}
var message_positions := {}
var _page: Control
var _rendered_app := ""
var _personal_log: VBoxContainer
var _personal_controls: VBoxContainer
var _personal_state: Array = []
var _personal_follow_pending := false
var _progress_mode := ""
var _progress_target := ""
var _progress_box: PanelContainer
var _progress_title: Label
var _progress_eta: Label
var _progress_bar: ProgressBar
var _progress_fill: StyleBoxFlat
var _queue_status: Dictionary = {}


func _init(state: DispatchSession) -> void:
	session = state


func render(app: String, page: Control) -> void:
	if app == "Dispatch" and app == _rendered_app and showing_personal and is_instance_valid(_personal_log) \
			and page.is_ancestor_of(_personal_log) and not personal_inbox.messages.is_empty():
		if _update_personal_thread():
			rendered.emit(page)
		return
	var prior_focus := page.get_viewport().gui_get_focus_owner()
	var focus_key := ""
	if app == _rendered_app and is_instance_valid(prior_focus) and page.is_ancestor_of(prior_focus):
		focus_key = str(prior_focus.get_meta("focus_key", ""))
	_rendered_app = app
	_page = page
	_personal_log = null
	_personal_state.clear()
	_personal_follow_pending = false
	_progress_mode = ""
	_progress_target = ""
	_progress_box = null
	_progress_title = null
	_progress_eta = null
	_progress_bar = null
	_progress_fill = null
	_queue_status.clear()
	TerminalUI.clear(_page)
	match app:
		"Dispatch":
			_dispatch()
		"Crews":
			_crews()
		"Shift Log":
			_log()
		"Police Line":
			_police()
		"End of Shift":
			_end_of_shift()
	if not focus_key.is_empty():
		for node in page.find_children("*", "Control", true, false):
			if node.get_meta("focus_key", "") == focus_key:
				node.grab_focus()
				break
	rendered.emit(page)


func _dispatch() -> void:
	var layout := TerminalUI.column(_page, 6)
	if personal_inbox != null:
		var tabs := TerminalUI.row(layout, 4)
		var work := TerminalUI.button(tabs, L10n.t("Заявки"), _switch_dispatch_tab.bind(false), "TabButton", "log", 28)
		work.set_meta("guide_target", "dispatch/work")
		var personal := TerminalUI.button(tabs, L10n.t("Личное"), _switch_dispatch_tab.bind(true), "TabButton", "chat", 28)
		TerminalUI.select(personal if showing_personal else work, "tab")
		if notifications != null:
			notifications.add_badge(work, "Dispatch", "", false)
			notifications.add_badge(personal, "Dispatch", PersonalInbox.TARGET)
		if showing_personal:
			_personal(layout)
			return
	_dispatch_cases(layout)


func _dispatch_cases(parent: Node) -> void:
	var row := TerminalUI.row(parent)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var queue := _section(row, tr("Case Queue"), 190, "dispatch/queue")
	var queue_panel := queue.get_parent() as Control
	row.resized.connect(func() -> void:
		queue_panel.custom_minimum_size.x = clampf(row.size.x * 0.21, 190.0, 235.0)
	)
	var heading := L10n.t("Расшифровка") if not transcript_case.is_empty() and transcript_case == selected_case else tr("Conversation")
	var conversation := _section(row, heading, 0, "dispatch/chat")
	var card := _section(row, tr("Applicant Record"), 208, "dispatch/card")
	var queue_list := TerminalUI.scrolling(queue)
	if session.cases.is_empty():
		TerminalUI.muted(queue_list, tr("No requests"))
	for record in session.cases:
		var case_id: String = record.id
		var name := _caller(record)
		var subject: String = record.issue if not str(record.issue).is_empty() else record.address
		if subject.is_empty():
			subject = L10n.t("Адрес не указан")
		var marker := _case_queue_marker(record)
		var caption := "%s, %s, %s, %s" % [name, subject, marker[0], record.time]
		var item := TerminalUI.button(queue_list, "", _select_case.bind(case_id), "QueueButton", "", 76)
		var lines := TerminalUI.column(TerminalUI.button_content(item, caption), 2)
		lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var heading_row := TerminalUI.row(lines, 4)
		heading_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_caller_avatar(heading_row, record, 22)
		var caller := TerminalUI.label(heading_row, name, 15, true)
		caller.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		caller.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var subject_row := TerminalUI.row(lines, 4)
		subject_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var issue := TerminalUI.label(subject_row, subject, 14)
		issue.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		issue.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		if session.incoming.get(record.source_id, {}).get("channel") == "call":
			var phone_tag := TerminalUI.label(subject_row, L10n.t("Звонок"), 12, true)
			phone_tag.add_theme_color_override("font_color", TerminalUI.BLUE)
		var metadata := TerminalUI.row(lines)
		metadata.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var status := TerminalUI.label(metadata, marker[0], 13, true)
		status.add_theme_color_override("font_color", marker[1])
		status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_queue_status[case_id] = status
		var deadline := DispatchSession.display_deadline(record)
		var stamp := record.time as String
		if deadline > 0 and record.status != "Closed":
			stamp = L10n.t("до ") + DispatchSession.format_time(deadline)
		TerminalUI.timestamp(metadata, stamp)
		item.set_meta("focus_key", "case/" + case_id)
		item.set_meta("guide_target", "case/" + case_id)
		if notifications != null:
			notifications.add_inline_badge(heading_row, "Dispatch", "case/" + case_id)
		_selected(item, "queue_row", case_id == selected_case)
		TerminalUI.stripe(item, marker[1])
	var record := session.case_by_id(selected_case)
	if record.is_empty():
		TerminalUI.muted(conversation, tr("Select a request to open the conversation."))
		TerminalUI.muted(card, tr("No active record"))
		return
	var editable: bool = not session.is_ended() and record.status != "Closed"
	var source: Dictionary = session.incoming.get(record.source_id, {})
	var from_call: bool = source.get("channel") == "call"
	var showing_transcript: bool = from_call and transcript_case == record.id
	if from_call:
		var tabs := TerminalUI.row(conversation, 5)
		var transcript := TerminalUI.button(tabs, L10n.t("Расшифровка звонка"), _switch_case_channel.bind(record.id, true), "TabButton", "phone")
		var chat := TerminalUI.button(tabs, L10n.t("Чат"), _switch_case_channel.bind(record.id, false), "TabButton", "chat")
		if notifications != null:
			notifications.add_badge(chat, "Dispatch", "case/" + record.id)
		TerminalUI.select(transcript if showing_transcript else chat, "tab")
	if showing_transcript:
		var context := TerminalUI.row(TerminalUI.panel(conversation, "status_bar", 5, 6), 6)
		var context_name := TerminalUI.label(context, _caller(record), 14, true)
		context_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		context_name.add_theme_color_override("font_color", TerminalUI.BLUE)
		var source_status := TerminalUI.label(context,
			L10n.t("На линии") if session.call.get("source_id") == record.source_id else L10n.t("Запись звонка"), 12)
		source_status.add_theme_color_override("font_color", TerminalUI.SOFT)
		_messages(conversation, "transcript/" + record.id, record.call_transcript,
			L10n.t("Расшифровка появится после ответа на звонок."), record, true)
		if session.call.get("source_id") == record.source_id:
			TerminalUI.button(conversation, L10n.t("Вернуться к звонку"), _modal.bind("call", {}), "", "phone")
	else:
		_case_chat(conversation, record, editable)
	_case_card(card, record, source, editable)


func _personal(parent: Node) -> void:
	var row := TerminalUI.row(parent, 6)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var sidebar := _personal_panel(row, Color("#242535"))
	sidebar.custom_minimum_size.x = 160
	var contacts := TerminalUI.column(sidebar, 7)
	var heading := TerminalUI.label(contacts, L10n.t("Контакты"), 13, true)
	heading.add_theme_color_override("font_color", Color("#b9acd4"))
	var thread := _personal_panel(row, Color("#171925"))
	thread.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var chat := TerminalUI.column(thread, 5)
	if personal_inbox.messages.is_empty():
		TerminalUI.muted(chat, L10n.t("Нет личных сообщений."))
		return
	if personal_inbox.is_blue_cat():
		_blue_cat_card(contacts)
	else:
		var contact := _personal_panel(contacts, Color("#393247"))
		TerminalUI.label(contact, personal_inbox.contact_name(), 15, true)
	TerminalUI.wrapped(chat, personal_inbox.contact_name(), 18, true)
	_personal_log = TerminalUI.scrolling(chat)
	_personal_log.add_theme_constant_override("separation", 4)
	_personal_controls = TerminalUI.column(chat, 4)
	_update_personal_thread()


func _update_personal_thread() -> bool:
	var choices := personal_inbox.blue_cat_choices()
	var state: Array = [personal_inbox.messages.size(), personal_inbox.photo_opened,
		personal_inbox.typing, personal_inbox.waiting_for_reply, choices]
	if state == _personal_state:
		return false
	var scroll := _personal_log.get_parent() as ScrollContainer
	var bar := scroll.get_v_scroll_bar()
	var follow := _personal_follow_pending or bar.value >= bar.max_value - bar.page - 3.0
	var first := _personal_log.get_child_count()
	if not _personal_state.is_empty() and (state[1] != _personal_state[1] or int(state[0]) < first):
		TerminalUI.clear(_personal_log)
		first = 0
	for index in range(first, int(state[0])):
		var entry: Dictionary = personal_inbox.messages[index]
		_personal_entry(entry)
		follow = follow or entry.outgoing
	_personal_state = state
	TerminalUI.clear(_personal_controls)
	if personal_inbox.typing:
		TerminalUI.muted(_personal_controls, personal_inbox.contact_name() + L10n.t(" печатает…"), 13)
	if not choices.is_empty():
		var options := HFlowContainer.new()
		options.add_theme_constant_override("h_separation", 5)
		options.add_theme_constant_override("v_separation", 5)
		_personal_controls.add_child(options)
		for index in choices:
			var caption: String = personal_inbox.blue_cat_reply_caption(index)
			var button := TerminalUI.button(options, caption, personal_inbox.ask_blue_cat.bind(index), "TabButton")
			TerminalUI.emphasis(button, DispatchNotifications.PERSONAL_COLOR)
	if personal_inbox.waiting_for_reply:
		var answers := TerminalUI.row(_personal_controls)
		for angry in [true, false]:
			var answer := TerminalUI.button(answers, L10n.t("Да") if angry else L10n.t("Нет"), personal_inbox.answer.bind(angry), "TabButton")
			answer.custom_minimum_size.x = 88
	if follow and not _personal_follow_pending:
		_follow_personal_tail(scroll)
	return true


func _personal_entry(entry: Dictionary) -> void:
	var bubble := _personal_panel(_personal_log, Color("#3b324d") if entry.outgoing else Color("#282d42"), 6)
	bubble.size_flags_horizontal = Control.SIZE_SHRINK_END if entry.outgoing else Control.SIZE_SHRINK_BEGIN
	var body := TerminalUI.column(bubble, 2)
	if entry.get("attachment", false):
		if personal_inbox.photo_opened and ResourceLoader.exists(PersonalInbox.CRASH_PHOTO):
			var photo := TextureRect.new()
			photo.texture = load(PersonalInbox.CRASH_PHOTO) as Texture2D
			photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			photo.custom_minimum_size = Vector2(PERSONAL_MESSAGE_WIDTH, 216)
			body.add_child(photo)
		else:
			TerminalUI.emphasis(TerminalUI.button(body, L10n.t("Открыть фотографию"), personal_inbox.open_photo), TerminalUI.BLUE)
	else:
		_message_body(body, entry.text)
	TerminalUI.timestamp(body, entry.time)


func _follow_personal_tail(scroll: ScrollContainer) -> void:
	_personal_follow_pending = true
	var tree := scroll.get_tree()
	await tree.process_frame
	await tree.process_frame
	if is_instance_valid(_personal_log) and is_instance_valid(scroll) and _personal_log.get_parent() == scroll:
		scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)
		_personal_follow_pending = false


func _blue_cat_card(parent: Node) -> void:
	var panel := _personal_panel(parent, Color("#19283b"), 10, Color("#536f98"))
	var card := TerminalUI.column(panel, 7)
	var portrait := TextureRect.new()
	portrait.texture = load(PersonalInbox.BLUE_CAT_PHOTO) as Texture2D
	portrait.custom_minimum_size = Vector2(132, 132)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(portrait)
	var name := TerminalUI.wrapped(card, PersonalInbox.BLUE_CAT, 15, true)
	name.add_theme_color_override("font_color", DispatchNotifications.PERSONAL_COLOR)
	TerminalUI.muted(card, L10n.t("Добавился сам"), 12)


func _personal_panel(parent: Node, color: Color, inset: int = 10, border: Color = Color("#5a506c")) -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border
	style.set_border_width_all(1)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		style.set_content_margin(side, inset)
	panel.add_theme_stylebox_override("panel", style)
	parent.add_child(panel)
	return panel


func _case_chat(conversation: VBoxContainer, record: Dictionary, editable: bool) -> void:
	if record.get("carried", false):
		var banner := TerminalUI.panel(conversation, "status_bar", 5, 6)
		var label := TerminalUI.label(banner, DispatchSession.HANDOFF_LABEL, 13, true)
		label.add_theme_color_override("font_color", TerminalUI.BLUE)
	_messages(conversation, "case/" + record.id, record.messages, tr("No messages"), record)
	if night != null and night.can_call_boss(record.id):
		TerminalUI.emphasis(TerminalUI.button(conversation, L10n.t("Перезвонить начальнику"), night.call_boss, "", "phone"))
	if night != null and editable:
		var waiting := night.resident_waiting(record.id)
		var options := night.questions(record.id)
		if not options.is_empty():
			var prompts := TerminalUI.column(conversation, 3)
			TerminalUI.muted(prompts, L10n.t("Уточнения для выезда"), 12)
			for key in options:
				var prompt := TerminalUI.button(prompts, options[key][0], func() -> void:
					channel_opened.emit("Dispatch", "case/" + record.id)
					night.ask_cat(record.id, key)
				, "", "", 30)
				prompt.alignment = HORIZONTAL_ALIGNMENT_LEFT
				prompt.set_meta("guide_target", "question/" + key)
				_wait_for_answer(prompt, waiting)
		var resident_prompts := night.resident_prompts(record.id)
		if not resident_prompts.is_empty():
			var prompts := TerminalUI.column(conversation, 3)
			TerminalUI.muted(prompts, L10n.t("Быстрые вопросы"), 12)
			for text in resident_prompts:
				var prompt := TerminalUI.button(prompts, text, func() -> void:
					channel_opened.emit("Dispatch", "case/" + record.id)
					night.ask_resident(record.id, text)
				, "", "", 29)
				prompt.alignment = HORIZONTAL_ALIGNMENT_LEFT
				_wait_for_answer(prompt, waiting)


func _dispatch_progress_state(case_id: String) -> Dictionary:
	if case_id.is_empty():
		return {}
	var record := session.case_by_id(case_id)
	if record.is_empty() or record.get("status") == "Closed":
		return {}
	var active_action: Dictionary = {}
	for i in range(session.dispatch_actions.size() - 1, -1, -1):
		var a: Dictionary = session.dispatch_actions[i]
		if str(a.get("case_id", "")) == case_id and str(a.get("state", "")) in ["en_route", "on_site"]:
			active_action = a
			break
	var pending_police := false
	if active_action.is_empty():
		for report: Dictionary in session.police_reports:
			if str(report.get("case_id", "")) == case_id and str(report.get("status", "")) == "Sent":
				pending_police = true
				break
	if active_action.is_empty() and not pending_police:
		return {}
	if not active_action.is_empty():
		var service: String = str(active_action.get("service", "crew"))
		var state: String = str(active_action.get("state", "en_route"))
		var responder: String = L10n.t("Полиция") if service == "police" else tr(str(active_action.get("responder", "")))
		if state == "en_route":
			var start_m := float(active_action.get("minute", session.minute))
			var arr_m := float(active_action.get("arrival_minute", start_m + 1.0))
			var left := maxi(1, int(arr_m) - session.minute)
			return {
				"title": responder + " · " + L10n.t("в пути"),
				"eta": L10n.t("~%d мин") % left,
				"ratio": clampf((float(session.minute) - start_m) / maxf(arr_m - start_m, 1.0), 0.08, 0.96),
				"accent": TerminalUI.BLUE if service == "police" else TerminalUI.AMBER,
			}
		var arr_m := float(active_action.get("arrived_minute", session.minute))
		var work_m := float(DispatchSession.CREW_WORK_MINUTES)
		var left := maxi(1, int(arr_m + work_m) - session.minute)
		return {
			"title": responder + " · " + L10n.t("на месте"),
			"eta": L10n.t("работа ~%d мин") % left,
			"ratio": clampf((float(session.minute) - arr_m) / maxf(work_m, 1.0), 0.10, 0.98),
			"accent": TerminalUI.GREEN,
		}
	return {
		"title": L10n.t("Полиция · рапорт отправлен"),
		"eta": L10n.t("ожидание патруля…"),
		"ratio": 0.18,
		"accent": TerminalUI.BLUE,
	}


func _crew_progress_state(crew_id: String) -> Dictionary:
	var crew := session.crew_by_id(crew_id)
	if crew.is_empty():
		return {}
	var name := tr(crew_id)
	for i in range(session.dispatch_actions.size() - 1, -1, -1):
		var a: Dictionary = session.dispatch_actions[i]
		if str(a.get("service", "")) == "crew" and str(a.get("responder", "")) == crew_id \
				and str(a.get("state", "")) in ["en_route", "on_site"]:
			var case_id: String = str(a.get("case_id", ""))
			var suffix := (" · " + case_id) if not case_id.is_empty() else ""
			if str(a.get("state", "")) == "en_route":
				var start_m := float(a.get("minute", session.minute))
				var arr_m := float(a.get("arrival_minute", start_m + 1.0))
				var left := maxi(1, int(arr_m) - session.minute)
				return {
					"title": name + " · " + L10n.t("в пути") + suffix,
					"eta": L10n.t("~%d мин") % left,
					"ratio": clampf((float(session.minute) - start_m) / maxf(arr_m - start_m, 1.0), 0.08, 0.96),
					"accent": TerminalUI.AMBER,
				}
			var arr_m := float(a.get("arrived_minute", session.minute))
			var work_m := float(DispatchSession.CREW_WORK_MINUTES)
			var left := maxi(1, int(arr_m + work_m) - session.minute)
			return {
				"title": name + " · " + L10n.t("на месте") + suffix,
				"eta": L10n.t("работа ~%d мин") % left,
				"ratio": clampf((float(session.minute) - arr_m) / maxf(work_m, 1.0), 0.10, 0.98),
				"accent": TerminalUI.GREEN,
			}
	if crew.get("status", "") == "Returning":
		var due := session.crew_return_due(crew_id)
		var total := float(DispatchSession.CREW_RETURN_MINUTES)
		var left := maxi(1, due - session.minute) if due >= 0 else 1
		var ratio := clampf(1.0 - float(left) / maxf(total, 1.0), 0.10, 0.96)
		return {
			"title": name + " · " + tr("Returning"),
			"eta": L10n.t("~%d мин") % left,
			"ratio": ratio,
			"accent": TerminalUI.BLUE,
		}
	return {}


func _police_progress_state() -> Dictionary:
	for i in range(session.dispatch_actions.size() - 1, -1, -1):
		var a: Dictionary = session.dispatch_actions[i]
		if str(a.get("service", "")) == "police" and str(a.get("state", "")) in ["en_route", "on_site"]:
			var case_id: String = str(a.get("case_id", ""))
			var suffix := (" · " + case_id) if not case_id.is_empty() else ""
			if str(a.get("state", "")) == "en_route":
				var start_m := float(a.get("minute", session.minute))
				var arr_m := float(a.get("arrival_minute", start_m + 1.0))
				var left := maxi(1, int(arr_m) - session.minute)
				return {
					"title": L10n.t("Полиция") + " · " + L10n.t("в пути") + suffix,
					"eta": L10n.t("~%d мин") % left,
					"ratio": clampf((float(session.minute) - start_m) / maxf(arr_m - start_m, 1.0), 0.08, 0.96),
					"accent": POLICE_ACCENT,
				}
			var arr_m := float(a.get("arrived_minute", session.minute))
			var work_m := float(DispatchSession.CREW_WORK_MINUTES)
			var left := maxi(1, int(arr_m + work_m) - session.minute)
			return {
				"title": L10n.t("Полиция") + " · " + L10n.t("на месте") + suffix,
				"eta": L10n.t("работа ~%d мин") % left,
				"ratio": clampf((float(session.minute) - arr_m) / maxf(work_m, 1.0), 0.10, 0.98),
				"accent": TerminalUI.GREEN,
			}
	for report: Dictionary in session.police_reports:
		if str(report.get("status", "")) == "Sent":
			var ref := session.report_label(report)
			var suffix := (" · " + ref) if not ref.is_empty() else ""
			return {
				"title": L10n.t("Полиция · рапорт отправлен") + suffix,
				"eta": L10n.t("ожидание патруля…"),
				"ratio": 0.18,
				"accent": POLICE_ACCENT,
			}
	return {}


func _progress_state_for(mode: String, target: String) -> Dictionary:
	match mode:
		"case":
			return _dispatch_progress_state(target)
		"crew":
			return _crew_progress_state(target)
		"police":
			return _police_progress_state()
	return {}


func _render_dispatch_progress(parent: VBoxContainer, mode: String, target: String, police_style: bool = false) -> void:
	_progress_mode = mode
	_progress_target = target
	if police_style:
		_progress_box = PanelContainer.new()
		var pstyle := StyleBoxFlat.new()
		pstyle.bg_color = POLICE_MSG_DESK_BG
		pstyle.border_width_left = 3
		pstyle.border_color = POLICE_ACCENT
		pstyle.content_margin_left = 8
		pstyle.content_margin_right = 7
		pstyle.content_margin_top = 4
		pstyle.content_margin_bottom = 4
		_progress_box.add_theme_stylebox_override("panel", pstyle)
		parent.add_child(_progress_box)
	else:
		_progress_box = TerminalUI.panel(parent, "message_system", 7, 4)
	_progress_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col := TerminalUI.column(_progress_box, 3)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var header := TerminalUI.row(col, 8)
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_progress_title = TerminalUI.label(header, "", 12, true)
	_progress_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_progress_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_progress_title.clip_text = true
	_progress_eta = TerminalUI.label(header, "", 12)
	_progress_eta.autowrap_mode = TextServer.AUTOWRAP_OFF
	_progress_eta.size_flags_horizontal = Control.SIZE_SHRINK_END
	_progress_eta.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_progress_eta.add_theme_color_override("font_color", TerminalUI.SOFT)
	_progress_bar = ProgressBar.new()
	_progress_bar.min_value = 0.0
	_progress_bar.max_value = 100.0
	_progress_bar.show_percentage = false
	_progress_bar.custom_minimum_size.y = 4
	_progress_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("#132030") if police_style else Color("#18221e")
	bg.set_corner_radius_all(2)
	_progress_fill = StyleBoxFlat.new()
	_progress_fill.set_corner_radius_all(2)
	_progress_bar.add_theme_stylebox_override("background", bg)
	_progress_bar.add_theme_stylebox_override("fill", _progress_fill)
	col.add_child(_progress_bar)
	_apply_dispatch_progress(_progress_state_for(mode, target))


func _apply_dispatch_progress(state: Dictionary) -> void:
	if not is_instance_valid(_progress_box):
		return
	if state.is_empty():
		_progress_box.hide()
		return
	var accent: Color = state.accent
	_progress_title.text = state.title
	_progress_title.add_theme_color_override("font_color", accent)
	_progress_eta.text = state.eta
	_progress_bar.value = float(state.ratio) * 100.0
	_progress_fill.bg_color = accent
	_progress_box.show()


func _case_queue_marker(record: Dictionary) -> Array:
	if session.case_awaiting_response(record):
		var urgent: bool = record.get("priority", "") == "urgent"
		return [L10n.t("Ждёт ответа"), TerminalUI.RED if urgent else TerminalUI.AMBER]
	return TerminalUI.case_marker(record)


## Updates the in-chat dispatch progress strip and awaiting-response queue badges in place on each game minute.
func update_dispatch_progress() -> void:
	if _rendered_app == "Dispatch" and not showing_personal:
		for case_id: String in _queue_status.keys():
			var raw: Variant = _queue_status[case_id]
			if not is_instance_valid(raw):
				_queue_status.erase(case_id)
				continue
			var lbl := raw as Label
			var rec := session.case_by_id(case_id)
			if not rec.is_empty():
				var m := _case_queue_marker(rec)
				lbl.text = m[0]
				lbl.add_theme_color_override("font_color", m[1])
	if _progress_mode.is_empty() or not is_instance_valid(_progress_box):
		return
	if _progress_mode == "case" and (_rendered_app != "Dispatch" or showing_personal):
		return
	if _progress_mode == "crew" and _rendered_app != "Crews":
		return
	if _progress_mode == "police" and _rendered_app != "Police Line":
		return
	_apply_dispatch_progress(_progress_state_for(_progress_mode, _progress_target))


func _wait_for_answer(prompt: Button, waiting: bool) -> void:
	if waiting:
		prompt.disabled = true
		prompt.tooltip_text = L10n.t("Дождись ответа на прошлый вопрос.")


func _case_card(card: VBoxContainer, record: Dictionary, _source: Dictionary, editable: bool) -> void:
	var boss_chat := str(record.get("source_id", "")) in [NightOne.INTRO + "-chat", NightOne.DEBRIEF + "-chat"]
	var fields := TerminalUI.scrolling(card)
	var identity := TerminalUI.row(fields, 8)
	_caller_avatar(identity, record, 36)
	var header := TerminalUI.column(identity, 1)
	header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	TerminalUI.wrapped(header, _caller(record), 16, true)
	if boss_chat:
		return
	TerminalUI.muted(header, record.id, 12)
	var location := str(record.address)
	if not str(record.unit).is_empty():
		location = ("%s · %s" % [location, record.unit]) if not location.is_empty() else str(record.unit)
	_field(fields, L10n.t("Адрес"), location)
	var priority := TerminalUI.case_priority(record)
	if not priority.is_empty():
		var deadline := DispatchSession.display_deadline(record)
		var timing := L10n.t("Можно передать утром") if record.priority == "routine" else L10n.t("До конца смены")
		if deadline > 0:
			timing = L10n.t("Отреагировать до ") + DispatchSession.format_time(deadline)
		_field(fields, priority, timing, "Urgent" if record.priority == "urgent" else "Open")
	if not str(record.issue).is_empty():
		_field(fields, L10n.t("Заметка диспетчера"), record.issue)
	var assigned: bool = not str(record.crew).is_empty()
	if assigned:
		_field(fields, tr("Assigned crew"), tr(record.crew))
	if record.status == "Closed":
		var marker := TerminalUI.case_marker(record)
		var status := TerminalUI.column(fields, 2)
		TerminalUI.muted(status, tr("Case status"), 13)
		TerminalUI.wrapped(status, marker[0], 15, true).add_theme_color_override("font_color", marker[1])
	elif session.case_awaiting_response(record):
		var marker := _case_queue_marker(record)
		var status := TerminalUI.column(fields, 2)
		TerminalUI.muted(status, tr("Case status"), 13)
		TerminalUI.wrapped(status, marker[0], 15, true).add_theme_color_override("font_color", marker[1])
	var assign := TerminalUI.button(card, L10n.t("Бригада назначена") if assigned else tr("Send Crew"),
		_modal.bind("assign", {"id": record.id}))
	assign.set_meta("guide_target", "assign")
	assign.disabled = not session.can_assign_case(record)
	if not assign.disabled:
		TerminalUI.emphasis(assign)
	if editable and assigned:
		var crew_chat := TerminalUI.button(card, L10n.t("Чат бригады"), _open_crew_chat.bind(record.crew), "", "chat")
		crew_chat.set_meta("guide_target", "crew_chat")
	var no_crew: bool = record.get("no_crew", false) or session.incoming.get(record.get("source_id", ""), {}).get("no_crew", false)
	if editable and no_crew:
		var hint := TerminalUI.muted(card, L10n.t("Бригаду на этот вызов отправить нельзя. Нужна полиция."), 12)
		hint.add_theme_color_override("font_color", TerminalUI.AMBER)
	elif editable and record.address_id.is_empty():
		var hint := TerminalUI.muted(card, L10n.t("Адрес не сообщён. Отправить бригаду пока нельзя."), 12)
		hint.add_theme_color_override("font_color", TerminalUI.AMBER)
	# The police line is introduced on night two; night one cases are handled by crews alone.
	if night == null or night is NightTwo or not night.automatic_story:
		var police := TerminalUI.button(card, tr("Contact Police"), _modal.bind("report", {"id": record.id}))
		TerminalUI.emphasis(police, TerminalUI.BLUE)
		police.disabled = session.dispatch_suspended or not editable
	var closed_label := L10n.t("Отклонить заявку") if night is NightTwo else tr("Close Case")
	var close := TerminalUI.button(card, closed_label, _modal.bind("close_case", {"id": record.id}))
	close.disabled = not editable or not str(record.crew).is_empty()


func _crews() -> void:
	var row := TerminalUI.row(_page)
	var roster := _section(row, tr("On-duty crews"), 330)
	var list := TerminalUI.scrolling(roster)
	var detail := _section(row, tr("Crew record"), 0, "crews/detail")
	for crew in session.crews:
		var entry := TerminalUI.button(list, "", _select_crew.bind(crew.id), "QueueButton", "", 43)
		var line := _crew_line(TerminalUI.button_content(entry, session.crew_caption(crew)), crew, 14, true)
		TerminalUI.stripe(entry, TerminalUI.status_color(crew.status))
		entry.set_meta("focus_key", "crew/" + str(crew.id))
		if crew.id == "Plumbing 01":
			entry.set_meta("guide_target", "crews/plumber")
		if notifications != null:
			notifications.add_inline_badge(line, "Crews", crew.id)
		_selected(entry, "queue_row", crew.id == selected_crew)
	var crew := session.crew_by_id(selected_crew)
	if crew.is_empty():
		TerminalUI.muted(detail, tr("No crew selected"))
		return
	_crew_line(detail, crew, 21)
	var record := session.case_by_id(crew.case_id)
	if not record.is_empty():
		_field(detail, tr("Current assignment"), "%s · %s" % [record.id, record.address])
	else:
		TerminalUI.muted(detail, tr("No active assignment"))
	_messages(detail, "crew/" + crew.id, crew.messages, tr("No crew messages"))
	if night != null:
		for entry in night.crew_updates(crew.id, crew.case_id):
			var forward := TerminalUI.button(detail, entry[2], _forward_crew_update.bind(crew.id, crew.case_id, entry[0]), "", "chat", 29)
			forward.alignment = HORIZONTAL_ALIGNMENT_LEFT
			if replies != null and replies.crew_busy(crew.id):
				forward.disabled = true
				forward.tooltip_text = tr("Wait for the crew to answer your last message.")
			forward.set_meta("guide_target", "crew/forward")
	var controls := TerminalUI.row(detail)
	var assign := TerminalUI.button(controls, tr("Assign"), _modal.bind("assign", {"crew": crew.id}))
	TerminalUI.emphasis(assign)
	assign.disabled = crew.status != "Available" or not session.cases.any(session.can_assign_case)


## A clarification goes out only once the crew has answered the previous message.
func _forward_crew_update(crew_id: String, case_id: String, question: String) -> void:
	if night == null or (replies != null and replies.crew_busy(crew_id)):
		return
	night.forward_crew_update(crew_id, case_id, question)


func _crew_line(parent: Node, crew: Dictionary, font_size: int, use_icon: bool = false) -> HBoxContainer:
	var line := TerminalUI.row(parent, 4)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if use_icon:
		var icon := TextureRect.new()
		icon.texture = TerminalUI.icon("crew")
		icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		icon.custom_minimum_size.x = 16
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_child(icon)
	var name := TerminalUI.label(line, tr(crew.id), font_size, true)
	if use_icon:
		var name_width := TerminalUI.BOLD.get_string_size(name.text, HORIZONTAL_ALIGNMENT_LEFT, -1, GameSettings.font(font_size)).x
		name.custom_minimum_size.x = ceilf(name_width)
	TerminalUI.label(line, "—", font_size)
	var status := TerminalUI.status_label(line, session.crew_status_label(crew.status), crew.status, font_size)
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.autowrap_mode = TextServer.AUTOWRAP_OFF
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return line


func _log() -> void:
	var layout := TerminalUI.column(_page)
	var toolbar := TerminalUI.row(layout)
	for filter in ["All", "Calls", "Messages", "Dispatches"]:
		var tab := TerminalUI.button(toolbar, tr(filter), _select_filter.bind(filter), "TabButton")
		tab.set_meta("focus_key", "tab/" + filter)
		_selected(tab, "tab", log_filter == filter)
	var split := TerminalUI.row(layout)
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var entries := _section(split, tr("Activity"), 310)
	var detail := _section(split, tr("Entry Details"))
	var list := TerminalUI.scrolling(entries)
	var count := 0
	for index in range(session.journal.size()):
		var entry := session.journal[index]
		if log_filter != "All" and entry.kind != log_filter:
			continue
		_log_row(list, index, entry)
		count += 1
	if count == 0:
		TerminalUI.muted(list, tr("No entries."))
	var selected := selected_log
	if selected.is_empty() or (log_filter != "All" and selected.kind != log_filter):
		TerminalUI.muted(detail, tr("Select an entry."))
		return
	var body := TerminalUI.scrolling(detail)
	var title := JournalView.rich(body, 18, false)
	title.text = JournalView.paint(JournalView.escape(L10n.t(selected.title)), JournalView.title_color(selected), true)
	var meta := JournalView.rich(body, 13)
	meta.text = JournalView.meta_line(session, selected)
	meta.meta_clicked.connect(_log_link)
	if not str(selected.detail).is_empty():
		var well := TerminalUI.panel(body, "text_well", 8, 10)
		var text := JournalView.rich(well, 15)
		text.text = JournalView.detail_text(session, selected)
		text.meta_clicked.connect(_log_link)
	var history := JournalView.case_history(session, str(selected.case_id))
	if history.size() > 1:
		TerminalUI.label(body, L10n.t("Хронология заявки %s") % selected.case_id, 13, true).add_theme_color_override(
			"font_color", TerminalUI.SOFT)
		var lines := PackedStringArray()
		for item in history:
			lines.append(JournalView.history_line(item[0], item[1], item[1] == selected))
		var timeline := JournalView.rich(body, 13)
		timeline.text = "\n".join(lines)
		timeline.meta_clicked.connect(_log_link)
	if not str(selected.case_id).is_empty():
		TerminalUI.emphasis(TerminalUI.button(body, tr("Open %s") % selected.case_id, _open_case.bind(selected.case_id)),
			TerminalUI.BLUE)


func _log_row(list: Node, index: int, entry: Dictionary) -> void:
	var caption := "%s · %s · %s" % [entry.time, JournalView.kind_tag(entry.kind), L10n.t(entry.title)]
	var button := TerminalUI.button(list, "", _select_log.bind(entry), "QueueButton", "", 51)
	button.clip_contents = true
	button.set_meta("focus_key", "log/%d" % index)
	_selected(button, "queue_row", entry == selected_log)
	TerminalUI.stripe(button, JournalView.kind_color(entry.kind))
	var padding := TerminalUI.button_content(button, caption)
	var stripe := ColorRect.new()
	stripe.color = JournalView.kind_color(entry.kind)
	stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(stripe)
	stripe.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	stripe.offset_right = 3
	var text := JournalView.rich(padding, 13, false)
	text.text = JournalView.row_text(session, entry)
	padding.minimum_size_changed.connect(func() -> void:
		if button.is_inside_tree():
			button.custom_minimum_size.y = maxf(51.0, padding.get_combined_minimum_size().y), CONNECT_DEFERRED)


func _log_link(meta: Variant) -> void:
	var target := str(meta)
	var value := target.get_slice(":", 1)
	match target.get_slice(":", 0):
		"case":
			if not session.case_by_id(value).is_empty():
				_open_case(value)
		"crew":
			_open_crew_chat(value)
		"log":
			var index := int(value)
			if index >= 0 and index < session.journal.size():
				log_filter = "All"
				_select_log(session.journal[index])


func _police() -> void:
	var row := TerminalUI.row(_page)
	var messages := _police_section(row, tr("Police Desk"), 0, "police/chat")
	var line := _police_section(row, tr("Police Line"), 228, "police/line")
	_messages(messages, "police", session.police_messages, tr("No messages"))
	var report := TerminalUI.button(line, tr("Send Report"), _modal.bind("report", {}))
	TerminalUI.emphasis(report, POLICE_ACCENT)
	report.disabled = session.dispatch_suspended or session.is_ended()
	if not session.police_reports.is_empty():
		var latest := session.police_reports[0]
		var latest_case: String = str(latest.get("case_id", ""))
		if not latest_case.is_empty() and not session.case_by_id(latest_case).is_empty():
			var group := TerminalUI.column(line, 1)
			TerminalUI.wrapped(group, tr("Latest report"), 13, true)
			var link := LinkButton.new()
			link.text = latest_case
			link.tooltip_text = L10n.t("Открыть заявку ") + latest_case
			link.focus_mode = Control.FOCUS_ALL
			link.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			link.add_theme_font_override("font", TerminalUI.BOLD)
			link.add_theme_font_size_override("font_size", 14)
			link.add_theme_color_override("font_color", POLICE_ACCENT)
			link.pressed.connect(_open_case.bind(latest_case))
			group.add_child(link)
		else:
			_field(line, tr("Latest report"), session.report_label(latest))
		_field(line, tr("Status"), tr(latest.status), latest.status)
		_field(line, tr("Incident address"), str(latest.address))
	var follow_up := session.case_by_id(session.incoming.get(NightTwo.SUBSTATION_CHECK, {}).get("case_id", ""))
	if follow_up.get("status") == "Open":
		var gen_btn := TerminalUI.button(line, L10n.t("Заявка на проверку генератора"), _open_case.bind(follow_up.id))
		gen_btn.clip_text = true
		gen_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		TerminalUI.emphasis(gen_btn, POLICE_ACCENT)


func _police_section(parent: Node, title: String, width: int = 0, guide_target: String = "") -> VBoxContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = POLICE_PANEL_BG
	style.border_color = POLICE_PANEL_BORDER
	style.set_border_width_all(1)
	style.set_content_margin_all(7)
	panel.add_theme_stylebox_override("panel", style)
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if width > 0:
		panel.custom_minimum_size.x = width
	else:
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not guide_target.is_empty():
		panel.set_meta("guide_target", guide_target)
	parent.add_child(panel)
	var body := TerminalUI.column(panel, 6)
	var header := PanelContainer.new()
	var hstyle := StyleBoxFlat.new()
	hstyle.bg_color = POLICE_HEADER_BG
	hstyle.border_color = POLICE_ACCENT
	hstyle.border_width_left = 3
	hstyle.border_width_bottom = 1
	hstyle.content_margin_left = 8
	hstyle.content_margin_right = 6
	hstyle.content_margin_top = 4
	hstyle.content_margin_bottom = 4
	header.add_theme_stylebox_override("panel", hstyle)
	body.add_child(header)
	var label := TerminalUI.label(header, title, 15, true)
	label.add_theme_color_override("font_color", Color("#d8ecff"))
	return body


func _end_of_shift() -> void:
	if night != null and night.summary_ready:
		var layout := TerminalUI.column(TerminalUI.panel(_page, "panel", 8, 12), 8)
		var summary := TerminalUI.row(TerminalUI.panel(layout, "text_well", 8, 12), 16)
		var heading := TerminalUI.column(summary, 5)
		heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var third := night as NightThree
		var interrupted := third != null and third.death_minute != -1
		var title := L10n.t("Диспетчер погиб") if interrupted else L10n.t("Ночь %d завершена") % night.shop.shift
		var end_time := DispatchSession.format_time(third.death_minute) if interrupted else "06:00 AM"
		TerminalUI.label(heading, title, 28, true)
		TerminalUI.muted(heading, session.date + "   12:00 AM – " + end_time, 13)
		var pay := TerminalUI.column(summary, 3)
		TerminalUI.label(pay, L10n.t("Выплата за смену"), 14, true)
		var wage := TerminalUI.status_label(pay, night.shop.money(night.summary_wage),
			"Verified" if night.summary_wage > 0 else "Closed", 24)
		wage.autowrap_mode = TextServer.AUTOWRAP_OFF
		if night is NightTwo and (night as NightTwo).service_bonus() > 0:
			TerminalUI.muted(pay, L10n.t("Проверка генератора · +%s") % night.shop.money((night as NightTwo).service_bonus()), 12)
		TerminalUI.label(layout, L10n.t("Выполнено заявок · %d из %d") % [night.score, night.incidents().size()], 17, true)
		var report := TerminalUI.column(layout, 4)
		for event: Dictionary in night.incidents():
			var completed: bool = night.outcomes.get(event.id, false)
			var case_id: String = session.incoming.get(event.id, {}).get("case_id", "")
			var record := session.case_by_id(case_id)
			var result := L10n.t("Не решена") if interrupted else L10n.t("Не решена до 6:00 AM")
			var color := "Unverified"
			if record.get("resolution") == "wrong_crew":
				result = L10n.t("Неверная бригада")
				color = "Declined"
			elif record.get("resolution") == "handoff":
				result = L10n.t("В следующую смену")
				color = "Connected"
			elif record.get("resolution") == "expired":
				result = L10n.t("Просрочена")
				color = "Declined"
			if completed:
				result = L10n.t("Отклонён") if event.id == NightTwo.FALSE_CALL else L10n.t("Выполнено")
				color = "Declined" if event.id == NightTwo.FALSE_CALL else "Verified"
			elif night.outcomes.has(event.id) and record.get("resolution") != "wrong_crew" \
					and (record.get("resolution") != "expired" or event.id == NightTwo.PIZZA):
				result = L10n.t("Заявительница погибла") if event.id == NightTwo.PIZZA else L10n.t("Неудачный выезд")
				color = "Declined"
			elif record.get("status") == "Closed" and not record.has("resolution"):
				result = L10n.t("Закрыто без результата")
				color = "Closed"
			var line := TerminalUI.row(TerminalUI.panel(report, "status_bar", 5, 5), 12)
			var issue := TerminalUI.label(line, event.issue, 15, true)
			issue.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var status := TerminalUI.status_label(line, result, color, 14)
			status.autowrap_mode = TextServer.AUTOWRAP_OFF
			status.custom_minimum_size.x = 245
			var open := TerminalUI.button(line, L10n.t("Открыть"), _open_case.bind(case_id), "", "", 27)
			open.custom_minimum_size.x = 92
			open.disabled = case_id.is_empty()
		var actions := TerminalUI.row(layout, 8)
		var secondary := HFlowContainer.new()
		secondary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		secondary.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		secondary.add_theme_constant_override("h_separation", 8)
		actions.add_child(secondary)
		var has_next_night := not interrupted and night.shop.shift < ShopAccount.campaign_length()
		TerminalUI.button(secondary, L10n.t("Журнал смены"), _open_app.bind("Shift Log"), "", "log")
		if has_next_night and night.shop.shift >= 2:
			TerminalUI.button(secondary, L10n.t("Закупки к смене"), _open_app.bind("Shop"), "", "cart")
		if personal_inbox != null and not personal_inbox.messages.is_empty():
			TerminalUI.emphasis(TerminalUI.button(secondary, L10n.t("Личные сообщения"), _open_personal), TerminalUI.BLUE)
		TerminalUI.button(secondary, L10n.t("В главное меню"), _modal.bind("night_return", {}))
		if has_next_night:
			var next := TerminalUI.button(actions, L10n.t("Начать ночь %d") % (night.shop.shift + 1),
				_modal.bind("next_night", {}), "TabButton", "", 48)
			next.custom_minimum_size.x = 216
			next.add_theme_font_size_override("font_size", 17)
			next.set_meta("focus_key", "next_night")
			TerminalUI.select(next, "tab", TerminalUI.GREEN)
		elif not interrupted:
			var finale := TerminalUI.button(actions, L10n.t("Конец демо"), _modal.bind("demo_end", {}), "TabButton", "", 48)
			finale.custom_minimum_size.x = 216
			finale.add_theme_font_size_override("font_size", 17)
			finale.set_meta("focus_key", "demo_end")
			TerminalUI.select(finale, "tab", TerminalUI.GREEN)
		return
	var layout := _section(_page, tr("Shift Handoff"))
	TerminalUI.label(layout, tr("06:00 AM"), 22, true)
	var body := TerminalUI.scrolling(layout)
	var count := 0
	for record in session.cases:
		if record.status != "Closed":
			TerminalUI.button(body, tr("%s · %s") % [record.id, record.issue], _open_case.bind(record.id))
			count += 1
	if count == 0:
		TerminalUI.muted(body, tr("No open cases."))
	var actions := TerminalUI.row(layout)
	TerminalUI.button(actions, tr("View Shift Log"), _open_app.bind("Shift Log"), "", "log")
	TerminalUI.button(actions, tr("Shut Down"), _modal.bind("shutdown", {}), "", "power")


func _section(parent: Node, name: String, width: int = 0, guide_target: String = "") -> VBoxContainer:
	var panel := TerminalUI.panel(parent, "panel", 8, 7)
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if width > 0:
		panel.custom_minimum_size.x = width
	else:
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var body := TerminalUI.column(panel, 6)
	var heading := TerminalUI.panel(body, "section_header", 6, 3)
	if not guide_target.is_empty():
		panel.set_meta("guide_target", guide_target)
	TerminalUI.label(heading, name, 15, true)
	return body


func _messages(parent: Node, channel: String, entries: Array, empty_text: String,
		case_record: Dictionary = {}, transcript: bool = false) -> void:
	var is_police := channel == "police"
	var well: PanelContainer
	if is_police:
		well = PanelContainer.new()
		var wstyle := StyleBoxFlat.new()
		wstyle.bg_color = POLICE_WELL_BG
		wstyle.border_color = POLICE_PANEL_BORDER
		wstyle.set_border_width_all(1)
		wstyle.set_content_margin_all(6)
		well.add_theme_stylebox_override("panel", wstyle)
		parent.add_child(well)
	else:
		well = TerminalUI.panel(parent, "text_well", 6, 6)
	well.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var layout := TerminalUI.column(well)
	var list := TerminalUI.scrolling(layout)
	if entries.is_empty():
		TerminalUI.muted(list, empty_text)
	for message: Dictionary in entries:
		if transcript:
			TerminalUI.phone_entry(list, message, _caller(case_record), case_record.address)
			continue
		var card_panel: PanelContainer
		if is_police:
			card_panel = PanelContainer.new()
			var mstyle := StyleBoxFlat.new()
			var from_dispatcher: bool = message.role == "Dispatcher"
			mstyle.bg_color = POLICE_MSG_DISPATCHER_BG if from_dispatcher else POLICE_MSG_DESK_BG
			mstyle.border_width_left = 3
			mstyle.border_color = TerminalUI.GREEN if from_dispatcher else POLICE_ACCENT
			mstyle.content_margin_left = 8
			mstyle.content_margin_right = 7
			mstyle.content_margin_top = 5
			mstyle.content_margin_bottom = 6
			card_panel.add_theme_stylebox_override("panel", mstyle)
			list.add_child(card_panel)
		else:
			var asset: String = {
				"Resident": "message_resident", "Dispatcher": "message_dispatcher",
				"Crew": "message_crew",
			}.get(message.role, "message_system")
			card_panel = TerminalUI.panel(list, asset, 6, 6)
		var block := TerminalUI.column(card_panel, 2)
		var metadata := TerminalUI.row(block)
		var speaker := _caller(case_record) if message.role == "Resident" and not case_record.is_empty() else tr(message.role)
		var role := TerminalUI.label(metadata, speaker, 13, true)
		role.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		role.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var role_color: Color = {
			"Resident": TerminalUI.BLUE, "Crew": TerminalUI.BLUE,
			"Dispatcher": TerminalUI.GREEN, "System": TerminalUI.AMBER,
			"Police Desk": POLICE_ACCENT,
		}.get(message.role, TerminalUI.INK)
		role.add_theme_color_override("font_color", role_color)
		var linked_case: String = message.get("case_id", "")
		var inline_police_link := is_police and not linked_case.is_empty() and str(message.text).begins_with(linked_case + " · ")
		if (is_police or channel.begins_with("crew/")) and not inline_police_link and not session.case_by_id(linked_case).is_empty():
			var link := LinkButton.new()
			link.text = linked_case
			link.tooltip_text = L10n.t("Открыть заявку ") + linked_case
			link.focus_mode = Control.FOCUS_ALL
			link.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			link.add_theme_font_override("font", TerminalUI.BOLD)
			link.add_theme_font_size_override("font_size", 13)
			link.add_theme_color_override("font_color", POLICE_ACCENT if is_police else TerminalUI.BLUE)
			link.pressed.connect(_open_case.bind(linked_case))
			metadata.add_child(link)
		TerminalUI.timestamp(metadata, message.time)
		if message.role == "Resident" and not case_record.is_empty() and not EMOTES.has(message.text):
			TerminalUI.address_text(block, message.text, str(case_record.get("address", "")), 15, TerminalUI.MONO)
		elif is_police:
			_police_message_body(block, str(message.text), linked_case if inline_police_link else "")
		else:
			_message_body(block, message.text, true)
	var scroll := list.get_parent() as ScrollContainer
	var previous: Dictionary = message_positions.get(channel, {"offset": 0, "at_end": true, "seen": 0})
	var jump := TerminalUI.button(layout, tr("New messages below"), Callable(), "TabButton", "down")
	jump.visible = not previous.at_end and previous.seen < entries.size()
	_restore_message_scroll(scroll, jump, channel, previous, entries.size())
	if replies != null and not transcript:
		var typing := DispatchTypingIndicator.new()
		typing.thread = channel
		layout.add_child(typing)
		replies.typing_changed.connect(typing.update_thread)
		typing.update_thread(channel, replies.typing_speaker(channel))
	if not case_record.is_empty():
		var case_id: String = str(case_record.get("id", ""))
		if not case_id.is_empty():
			_render_dispatch_progress(layout, "case", case_id)
	elif channel.begins_with("crew/"):
		_render_dispatch_progress(layout, "crew", channel.trim_prefix("crew/"))
	elif is_police:
		_render_dispatch_progress(layout, "police", "", true)


func _police_message_body(parent: Node, text: String, link_case_id: String = "") -> void:
	var rtl := RichTextLabel.new()
	rtl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	rtl.bbcode_enabled = true
	rtl.fit_content = true
	rtl.scroll_active = false
	rtl.selection_enabled = false
	rtl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rtl.add_theme_font_override("normal_font", TerminalUI.MONO)
	rtl.add_theme_font_override("bold_font", TerminalUI.BOLD)
	rtl.add_theme_font_size_override("normal_font_size", 15)
	rtl.add_theme_font_size_override("bold_font_size", 15)
	rtl.add_theme_color_override("default_color", POLICE_TEXT)
	var clickable := not link_case_id.is_empty() and not session.case_by_id(link_case_id).is_empty()
	rtl.mouse_filter = Control.MOUSE_FILTER_PASS if clickable else Control.MOUSE_FILTER_IGNORE
	if clickable:
		rtl.meta_underlined = true
		rtl.meta_clicked.connect(func(meta: Variant) -> void: _open_case(str(meta)))
	var safe := text.replace("[", "[lb]")
	var lines := safe.split("\n")
	var head := lines[0]
	var formatted := head
	var sep := head.find(" · ")
	if sep > 0:
		var prefix := head.substr(0, sep)
		var rest := head.substr(sep + 3)
		var tag := ("[url=%s][color=#6cb6ff][b]%s[/b][/color][/url]" % [link_case_id, prefix]) if clickable \
			else ("[color=#6cb6ff][b]%s[/b][/color]" % prefix)
		var urgent := tr("Urgent")
		if rest.begins_with(urgent + " | "):
			var addr := rest.substr(urgent.length() + 3)
			formatted = "%s · [color=#f0746c][b]%s[/b][/color] | [color=#e8c383]%s[/color]" % [tag, urgent, addr]
		elif rest.contains(" | "):
			var parts := rest.split(" | ", false, 1)
			formatted = "%s · [color=#9ec8f0]%s[/color] | [color=#e8c383]%s[/color]" % [tag, parts[0], parts[1]]
		else:
			formatted = "%s · %s" % [tag, rest]
	if lines.size() > 1:
		formatted += "\n" + "\n".join(lines.slice(1))
	rtl.text = formatted
	parent.add_child(rtl)


func _message_body(parent: Node, text: String, mono: bool = false) -> void:
	if EMOTES.has(text):
		var emote := TextureRect.new()
		emote.texture = EMOTES[text][0]
		emote.tooltip_text = EMOTES[text][1]
		emote.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		emote.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		emote.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		emote.custom_minimum_size = Vector2(24, 24)
		emote.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		parent.add_child(emote)
	elif mono:
		var line := TerminalUI.wrapped(parent, text, 15)
		line.add_theme_font_override("font", TerminalUI.MONO)
	else:
		var line := TerminalUI.wrapped(parent, text, 15)
		var natural_width := line.get_theme_font("font").get_multiline_string_size(text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, line.get_theme_font_size("font_size")).x
		line.custom_minimum_size.x = minf(ceilf(natural_width), PERSONAL_MESSAGE_WIDTH)


func _restore_message_scroll(scroll: ScrollContainer, jump: Button, channel: String,
		previous: Dictionary, count: int) -> void:
	await scroll.get_tree().process_frame
	if not is_instance_valid(scroll) or scroll.is_queued_for_deletion():
		return
	var bar := scroll.get_v_scroll_bar()
	var at_end := func() -> bool: return bar.value >= bar.max_value - bar.page - 2
	bar.value = bar.max_value if previous.at_end else previous.offset
	var remember := func(_value: float) -> void:
		var bottom: bool = at_end.call()
		var last_seen := count if bottom else int(message_positions.get(channel, previous).seen)
		message_positions[channel] = {"offset": bar.value, "at_end": bottom, "seen": last_seen}
		if bottom:
			jump.hide()
	remember.call(bar.value)
	bar.value_changed.connect(remember)
	jump.pressed.connect(func() -> void: bar.value = bar.max_value)


func _field(parent: Node, title: String, value: String, status: String = "") -> void:
	var group := TerminalUI.column(parent, 1)
	TerminalUI.wrapped(group, title, 13, true)
	if status.is_empty():
		TerminalUI.wrapped(group, value if not value.is_empty() else "—", 14)
	else:
		TerminalUI.status_label(group, value, status)


func _caller(record: Dictionary) -> String:
	return record.name if not str(record.name).is_empty() else tr("Unknown caller")


func _caller_avatar(parent: Node, record: Dictionary, edge: int) -> void:
	var kind := night.caller_avatar(record.source_id) if night != null else "neutral"
	var portrait := TextureRect.new()
	portrait.texture = CALLER_AVATARS.get(kind, CALLER_AVATARS.neutral)
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.custom_minimum_size = Vector2(edge, edge)
	portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(portrait)


func _selected(button: Button, skin: String, active: bool) -> void:
	if active:
		TerminalUI.select(button, skin)


func _select_case(id: String) -> void:
	show_case(id)
	channel_opened.emit("Dispatch", "case/" + id)
	render("Dispatch", _page)


func show_case(id: String, transcript: bool = true) -> void:
	showing_personal = false
	selected_case = id
	var record := session.case_by_id(id)
	transcript_case = id if transcript and session.incoming.get(record.get("source_id", ""), {}).get("channel") == "call" else ""


func show_personal() -> void:
	showing_personal = true
	channel_opened.emit("Dispatch", PersonalInbox.TARGET)


func _switch_dispatch_tab(personal: bool) -> void:
	if personal:
		show_personal()
	else:
		showing_personal = false
		if not selected_case.is_empty() and transcript_case != selected_case:
			channel_opened.emit("Dispatch", "case/" + selected_case)
	render("Dispatch", _page)


func _switch_case_channel(id: String, transcript: bool) -> void:
	show_case(id, transcript)
	if not transcript:
		channel_opened.emit("Dispatch", "case/" + id)
	render("Dispatch", _page)


func _select_crew(id: String) -> void:
	selected_crew = id
	channel_opened.emit("Crews", id)
	render("Crews", _page)


func _select_address(address: String) -> void:
	selected_address = address
	render("Directory", _page)


func _select_filter(filter: String) -> void:
	log_filter = filter
	selected_log = {}
	render("Shift Log", _page)


func _select_log(entry: Dictionary) -> void:
	selected_log = entry
	render("Shift Log", _page)


func _open_case(id: String) -> void:
	show_case(id)
	_open_app("Dispatch")


func _open_crew_chat(id: String) -> void:
	selected_crew = id
	_open_app("Crews")


func _open_app(app: String) -> void:
	open_application.emit(app)


func _modal(kind: String, context: Dictionary) -> void:
	request_modal.emit(kind, context)


func _open_personal() -> void:
	show_personal()
	open_application.emit("Dispatch")
