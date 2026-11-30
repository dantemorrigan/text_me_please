class_name PersonalInbox
extends Node

signal changed
signal message_received
signal thread_deleted
signal reboot_requested

const TARGET := "personal"
const CONTACT := "Джонни"
const ANONYMOUS := "Неизвестный контакт"
const CRASH_PHOTO := "res://assets/terminal/personal/ditch.jpg"
const QUESTION := "Ты на меня злишься?"
const DELETION_REBOOT_DELAY := 2.0
enum ReplyPhase { IDLE, TYPING, EMOTE, REBOOT }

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


func _ready() -> void:
	_reply_timer = Timer.new()
	_reply_timer.one_shot = true
	_reply_timer.timeout.connect(_advance_reply)
	add_child(_reply_timer)


func snapshot() -> Dictionary:
	return {
		"messages": messages, "waiting": waiting_for_reply, "typing": typing, "shift": _shift,
		"photo_opened": photo_opened, "offered": _offered, "phase": _phase, "angry": _angry, "reply_delay": _reply_timer.time_left,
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
	if _phase != ReplyPhase.IDLE:
		_reply_timer.start(maxf(0.01, data.reply_delay))


func begin_shift(number: int) -> void:
	_reply_timer.stop()
	_phase = ReplyPhase.IDLE
	_shift = number
	_offered = false
	photo_opened = false
	waiting_for_reply = false
	typing = false
	messages.clear()
	changed.emit()


func offer() -> void:
	if _shift != 1 or _offered:
		return
	_offered = true
	waiting_for_reply = true
	_append(QUESTION)
	message_received.emit()


func contact_name() -> String:
	return ANONYMOUS if _shift == 2 else CONTACT


func answered_angry() -> bool:
	return _angry


func offer_crash_photo() -> void:
	if _shift != 2 or _offered:
		return
	_offered = true
	messages.append({"text": "1 вложение", "outgoing": false, "time": session.time_label(), "attachment": true})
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
	typing = true
	_angry = angry
	_phase = ReplyPhase.TYPING
	_reply_timer.start(0.6)
	_append("Да" if angry else "Нет", true)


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
				_append("хорошо")
		ReplyPhase.REBOOT:
			_phase = ReplyPhase.IDLE
			reboot_requested.emit()


func _append(text: String, outgoing: bool = false) -> void:
	messages.append({"text": text, "outgoing": outgoing, "time": session.time_label()})
	changed.emit()
