class_name PersonalInbox
extends Node

signal changed
signal message_received
signal thread_deleted
signal reboot_requested

const TARGET := "personal"
const _CONTACT_RU := "Джонни"
static var CONTACT: String:
	get:
		return L10n.data(&"personal_inbox.CONTACT", _CONTACT_RU)
const _ANONYMOUS_RU := "Неизвестный контакт"
static var ANONYMOUS: String:
	get:
		return L10n.data(&"personal_inbox.ANONYMOUS", _ANONYMOUS_RU)
const _BLUE_CAT_RU := "Мистер Синий Кот"
static var BLUE_CAT: String:
	get:
		return L10n.data(&"personal_inbox.BLUE_CAT", _BLUE_CAT_RU)
const BLUE_CAT_PHOTO := "res://assets/terminal/personal/mister_blue_cat.jpg"
const BLUE_CAT_MINUTES := [84, 251, 340]
const _BLUE_CAT_REPLIES_RU := [
	["Кто ты?", "Подумай, может вспомнишь. Или захочешь вспомнить.", 1],
	["В чём же я запутался?", "В том, что было сначала. И в том, что ты рассказывал потом.", 2],
	["Откуда ты меня знаешь?", "Если я назову место, ты скажешь, что никогда там не был.", 3],
	["Я не понимаю, о чём ты.", "Я знаю. Ты уже так говорил.", 1],
]
static var BLUE_CAT_REPLIES: Array:
	get:
		return L10n.data(&"personal_inbox.BLUE_CAT_REPLIES", _BLUE_CAT_REPLIES_RU)
const _BLUE_CAT_N5_REPLIES_RU := [
	["Мне нечего вспоминать.", "Есть. Просто так проще спать днём.", 1],
	["Оставь меня в покое.", "Нет.", 1],
	["Я ничего не делал.", "Ты сам в это веришь?", 2],
	["Зачем тебе это?", "Хочу услышать это от тебя, а не из чужих сводок.", 2],
]
static var BLUE_CAT_N5_REPLIES: Array:
	get:
		return L10n.data(&"personal_inbox.BLUE_CAT_N5_REPLIES", _BLUE_CAT_N5_REPLIES_RU)
const CRASH_PHOTO := "res://assets/terminal/personal/ditch.jpg"
const _QUESTION_RU := "Ты на меня злишься?"
static var QUESTION: String:
	get:
		return L10n.data(&"personal_inbox.QUESTION", _QUESTION_RU)
const DELETION_REBOOT_DELAY := 2.0
const JOHNNY_REMINDER_MINUTES := 12
const BLUE_CAT_REMINDER_MINUTES := 25
enum ReplyPhase { IDLE, TYPING, EMOTE, REBOOT, BLUE_CAT }

var session: DispatchSession
var messages: Array[Dictionary] = []
var waiting_for_reply := false
var photo_opened := false
var typing := false
var _shift := 0
var _offered := false
var _phase := ReplyPhase.IDLE
var _angry := false
var _reply_timer: Timer
var _reminder_due := -1
var blue_cat_contacted := false
var blue_cat_attack_pending := false
var _blue_cat_beat := 0
var _blue_cat_n5_beat := 0
var _blue_cat_last_beat := -32
var _blue_cat_asked: Array[int] = []
var _blue_cat_n5_asked: Array[int] = []
var _blue_cat_reply := -1
var _custom_replies: Array = []
var _custom_asked: Array[int] = []


func _ready() -> void:
	_reply_timer = Timer.new()
	_reply_timer.one_shot = true
	_reply_timer.timeout.connect(_advance_reply)
	add_child(_reply_timer)
	session.clock_changed.connect(_remind_after_silence)


func snapshot() -> Dictionary:
	var cat := blue_cat_state()
	cat.erase("history")
	return {
		"messages": messages, "waiting": waiting_for_reply, "typing": typing, "shift": _shift,
		"photo_opened": photo_opened, "offered": _offered, "phase": _phase, "angry": _angry, "reply_delay": _reply_timer.time_left,
		"blue_cat": cat, "reminder_due": _reminder_due,
	}


func restore(data: Dictionary) -> void:
	messages.assign(data.messages)
	waiting_for_reply = data.waiting
	typing = data.typing
	_shift = data.shift
	photo_opened = data.get("photo_opened", false)
	_offered = data.offered
	_phase = data.phase
	_angry = data.angry
	_restore_blue_cat(data.get("blue_cat", {}))
	_reminder_due = data.get("reminder_due", -1)
	if not data.has("reminder_due") and waiting_for_reply and not messages.is_empty():
		_reminder_due = DispatchSession.message_minute(messages[0].time) + JOHNNY_REMINDER_MINUTES
	if _phase != ReplyPhase.IDLE:
		_reply_timer.start(maxf(0.01, data.reply_delay))


func begin_shift(number: int, carryover: Dictionary = {}) -> void:
	_reply_timer.stop()
	_phase = ReplyPhase.IDLE
	_shift = number
	_offered = false
	photo_opened = false
	waiting_for_reply = false
	typing = false
	_reminder_due = -1
	messages.clear()
	_restore_blue_cat(carryover)
	if _shift >= 4 and messages.is_empty():
		_seed_prior_blue_cat()
	if is_blue_cat() and _blue_cat_reply != -1:
		_phase = ReplyPhase.BLUE_CAT
		typing = true
		_reply_timer.start(0.8)
	changed.emit()


func offer(force: bool = false) -> void:
	if (not force and _shift != 1) or _offered:
		return
	_offered = true
	waiting_for_reply = true
	_reminder_due = session.minute + JOHNNY_REMINDER_MINUTES
	_append(QUESTION)
	message_received.emit()


func contact_name() -> String:
	if is_blue_cat():
		return BLUE_CAT
	return ANONYMOUS if _shift == 2 else CONTACT


func answered_angry() -> bool:
	return _angry


func reboot_pending() -> bool:
	return _angry and _phase in [ReplyPhase.TYPING, ReplyPhase.EMOTE, ReplyPhase.REBOOT]


func offer_crash_photo(force: bool = false) -> void:
	if (not force and _shift != 2) or (not force and _offered):
		return
	_offered = true
	messages.append({"text": L10n.t("1 вложение"), "outgoing": false, "time": session.time_label(), "attachment": true})
	changed.emit()
	message_received.emit()


func open_photo() -> void:
	if not photo_opened:
		photo_opened = true
		changed.emit()


func answer(angry: bool) -> void:
	if not waiting_for_reply:
		return
	waiting_for_reply = false
	_reminder_due = -1
	typing = true
	_angry = angry
	_phase = ReplyPhase.TYPING
	_reply_timer.start(0.6)
	_append(L10n.t("Да") if angry else L10n.t("Нет"), true)


func is_blue_cat() -> bool:
	return _shift >= 3


func blue_cat_state() -> Dictionary:
	if not is_blue_cat():
		return {}
	return {
		"history": messages.duplicate(true), "beat": _blue_cat_beat, "n5_beat": _blue_cat_n5_beat,
		"asked": _blue_cat_asked.duplicate(), "n5_asked": _blue_cat_n5_asked.duplicate(),
		"last_beat": _blue_cat_last_beat,
		"pending_reply": _blue_cat_reply, "contacted": blue_cat_contacted, "attack_pending": blue_cat_attack_pending,
	}


func _seed_prior_blue_cat() -> void:
	_blue_cat_beat = BLUE_CAT_MINUTES.size()
	_blue_cat_asked.assign([0, 1, 2, 3])
	messages.append({"time": "1:24 AM", "text": L10n.t("Ты запутался. Это бывает, когда слишком долго повторяешь одну и ту же версию у себя в голове."), "outgoing": false})
	messages.append({"time": "4:11 AM", "text": L10n.t("Страшно, наверное, жить, когда в голове сплошной туман, не так ли?"), "outgoing": false})
	messages.append({"time": "5:40 AM", "text": L10n.t("Можешь не отвечать. Я ещё напишу."), "outgoing": false})
	if _shift >= 5:
		messages.append({"time": "5:42 AM", "text": L10n.t("Я до сих пор жду, когда ты скажешь зачем ты это сделал."), "outgoing": false})


func _restore_blue_cat(data: Dictionary) -> void:
	_blue_cat_beat = data.get("beat", 0)
	_blue_cat_n5_beat = data.get("n5_beat", 0)
	_blue_cat_last_beat = data.get("last_beat", -32)
	_blue_cat_asked.assign(data.get("asked", []))
	_blue_cat_n5_asked.assign(data.get("n5_asked", []))
	_blue_cat_reply = data.get("pending_reply", -1)
	blue_cat_contacted = data.get("contacted", false)
	blue_cat_attack_pending = data.get("attack_pending", false)
	if is_blue_cat() and data.has("history"):
		messages.assign(data.history)


func update_blue_cat(force: bool = false) -> void:
	if (not force and _shift != 3) or session.is_ended() or _blue_cat_beat >= BLUE_CAT_MINUTES.size():
		return
	if typing or (not force and session.minute < maxi(BLUE_CAT_MINUTES[_blue_cat_beat], _blue_cat_last_beat + 32)):
		return
	var text: String
	match _blue_cat_beat:
		0:
			text = L10n.t("Ты запутался. Это бывает, когда слишком долго повторяешь одну и ту же версию у себя в голове.")
			blue_cat_attack_pending = true
		1:
			text = L10n.t("Страшно, наверное, жить, когда в голове сплошной туман, не так ли?")
		_:
			text = L10n.t("Не пропадаю :)") if blue_cat_contacted \
				else L10n.t("Можешь не отвечать. Я ещё напишу.")
	_blue_cat_beat += 1
	_blue_cat_last_beat = session.minute
	_reminder_due = session.minute + BLUE_CAT_REMINDER_MINUTES if _blue_cat_beat < BLUE_CAT_MINUTES.size() and not blue_cat_choices().is_empty() else -1
	_append(text)
	message_received.emit()


func _remind_after_silence() -> void:
	if _reminder_due < 0 or session.minute < _reminder_due or session.is_ended() or typing:
		return
	_reminder_due = -1
	if waiting_for_reply:
		_append(L10n.t("Ты тут?"))
	elif is_blue_cat() and not blue_cat_choices().is_empty():
		_append(L10n.t("Ты ещё здесь?"))
	else:
		return
	message_received.emit()


func offer_final_blue_cat_message() -> void:
	if _shift != 4 or session.is_ended():
		return
	_append(L10n.t("Спрошу теперь я. На том повороте ты выключил радио. Зачем?") if blue_cat_contacted else
		L10n.t("Я до сих пор жду, когда ты скажешь зачем ты это сделал."))
	message_received.emit()


func offer_night_five_blue_cat(beat: int) -> void:
	if _shift != 5 or session.is_ended():
		return
	var entry: Dictionary = NightFive.personal_messages()[beat]
	_blue_cat_n5_beat = maxi(_blue_cat_n5_beat, beat + 1)
	var sender := str(entry.get("sender", "")).strip_edges()
	var text := str(entry.text)
	_append("%s: %s" % [sender, text] if not sender.is_empty() and sender != BLUE_CAT else text)
	message_received.emit()


func _night_five_reply_table() -> Array:
	var table: Array = []
	var entries := NightFive.personal_messages()
	for beat in range(entries.size()):
		var replies: Variant = entries[beat].get("replies", null)
		if replies == null and not entries[beat].has("sender"):
			for row: Array in BLUE_CAT_N5_REPLIES:
				if int(row[2]) == beat + 1:
					table.append(row)
		elif replies is Array:
			for reply in replies:
				if reply is Dictionary and not str(reply.get("prompt", "")).strip_edges().is_empty():
					table.append([str(reply.prompt), str(reply.get("answer", "")), beat + 1])
				elif reply is Array and reply.size() >= 2 and not str(reply[0]).strip_edges().is_empty():
					table.append([str(reply[0]), str(reply[1]), beat + 1])
	return table


func offer_custom_message(entry: Dictionary) -> void:
	if session.is_ended():
		return
	var text := str(entry.get("text", "")).strip_edges()
	if text.is_empty():
		return
	var sender := str(entry.get("sender", "")).strip_edges()
	var line := ("%s: %s" % [sender, text]) if not sender.is_empty() and sender != BLUE_CAT else text
	_append(line)
	var raw_replies: Variant = entry.get("replies", [])
	if raw_replies is Array and not raw_replies.is_empty():
		for item in raw_replies:
			if item is Dictionary:
				var prompt := str(item.get("prompt", "")).strip_edges()
				var answer := str(item.get("answer", "")).strip_edges()
				if not prompt.is_empty():
					_custom_replies.append([prompt, answer])
			elif item is Array and item.size() >= 2:
				_custom_replies.append([str(item[0]), str(item[1])])
	message_received.emit()


func blue_cat_reply_caption(index: int) -> String:
	if _shift >= 6 and index < _custom_replies.size():
		return str(_custom_replies[index][0])
	var table: Array = _night_five_reply_table() if _shift == 5 else BLUE_CAT_REPLIES
	return str(table[index][0])


func blue_cat_choices() -> Array[int]:
	var available: Array[int] = []
	if not is_blue_cat() or typing or session.is_ended():
		return available
	if _shift >= 6:
		for index in range(_custom_replies.size()):
			if index not in _custom_asked:
				available.append(index)
		return available
	if _shift == 5:
		var table := _night_five_reply_table()
		for index in range(table.size()):
			if _blue_cat_n5_beat >= int(table[index][2]) and index not in _blue_cat_n5_asked:
				available.append(index)
		return available
	for index in range(BLUE_CAT_REPLIES.size()):
		if _blue_cat_beat >= int(BLUE_CAT_REPLIES[index][2]) and index not in _blue_cat_asked:
			available.append(index)
	return available


func ask_blue_cat(index: int) -> void:
	if index not in blue_cat_choices():
		return
	if _shift >= 6:
		_custom_asked.append(index)
	elif _shift >= 5:
		_blue_cat_n5_asked.append(index)
	else:
		_blue_cat_asked.append(index)
	_reminder_due = -1
	_blue_cat_reply = index
	blue_cat_contacted = true
	typing = true
	_phase = ReplyPhase.BLUE_CAT
	_reply_timer.start(0.8)
	_append(blue_cat_reply_caption(index), true)


func _advance_reply() -> void:
	match _phase:
		ReplyPhase.TYPING:
			typing = false
			_phase = ReplyPhase.EMOTE
			_reply_timer.start(1.6 if _angry else 0.4)
			_append(":cry:" if _angry else ":smile:")
		ReplyPhase.EMOTE:
			if _angry:
				_phase = ReplyPhase.REBOOT
				_reply_timer.start(DELETION_REBOOT_DELAY)
				messages.clear()
				changed.emit()
				thread_deleted.emit()
			else:
				_phase = ReplyPhase.IDLE
				_append(L10n.t("хорошо"))
		ReplyPhase.REBOOT:
			_phase = ReplyPhase.IDLE
			reboot_requested.emit()
		ReplyPhase.BLUE_CAT:
			var reply := _blue_cat_reply
			_blue_cat_reply = -1
			typing = false
			_phase = ReplyPhase.IDLE
			if _shift >= 6:
				if reply >= 0 and reply < _custom_replies.size():
					var text := str(_custom_replies[reply][1]).strip_edges()
					if not text.is_empty():
						_append(text)
						message_received.emit()
				return
			var table: Array = _night_five_reply_table() if _shift == 5 else BLUE_CAT_REPLIES
			if reply >= 0 and reply < table.size():
				_append(table[reply][1])
				message_received.emit()


func _append(text: String, outgoing: bool = false) -> void:
	messages.append({"text": text, "outgoing": outgoing, "time": session.time_label()})
	changed.emit()
