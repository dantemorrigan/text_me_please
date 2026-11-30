class_name SurveillanceSystem
extends RefCounted

signal changed
signal door_actuated(door: StringName, state: Door)

enum SignalState { ONLINE, OFFLINE, RESTARTING }
enum Door { CLOSED, OPEN, LOCKED }

const CHANNELS := [
	{"name": "Main Entrance", "location": "Alley", "door": &"street", "feed": "cam_01_alley.png"},
	{"name": "Dispatch Room", "location": "Corridor", "door": &"office", "feed": "cam_02_corridor.png"},
	{"name": "Service Stairs", "location": "Stairwell", "door": &"", "feed": "cam_03_service_stairs.png"},
]
const FEED_PATH := "res://assets/terminal/cameras/feeds/"

var selected := 0
var _signals: Array[SignalState] = [SignalState.ONLINE, SignalState.ONLINE, SignalState.ONLINE]
var _restart_generations: Array[int] = [0, 0, 0]
var _replacement_feeds: Dictionary[int, Texture2D] = {}
var _doors: Dictionary[StringName, Door] = {&"street": Door.CLOSED, &"office": Door.CLOSED}


func channel(index: int) -> Dictionary:
	return CHANNELS[index]


func select(index: int) -> void:
	if index >= 0 and index < CHANNELS.size() and index != selected:
		selected = index
		changed.emit()


func signal_state(index: int) -> SignalState:
	return _signals[index]


func feed(index: int) -> Texture2D:
	if _replacement_feeds.has(index):
		return _replacement_feeds[index]
	return load(FEED_PATH + CHANNELS[index].feed) as Texture2D


func feed_video(index: int) -> VideoStream:
	if _replacement_feeds.has(index):
		return null
	var path := FEED_PATH + str(CHANNELS[index].feed).get_basename() + ".ogv"
	return load(path) as VideoStream if ResourceLoader.exists(path) else null


func set_feed(index: int, image: Texture2D) -> void:
	if index < 0 or index >= CHANNELS.size():
		return
	if image == null:
		_replacement_feeds.erase(index)
	else:
		_replacement_feeds[index] = image
	changed.emit()


func set_online(index: int, online: bool) -> void:
	if index < 0 or index >= CHANNELS.size():
		return
	_restart_generations[index] += 1
	_signals[index] = SignalState.ONLINE if online else SignalState.OFFLINE
	changed.emit()


func begin_restart(index: int) -> int:
	if index < 0 or index >= CHANNELS.size() or _signals[index] == SignalState.RESTARTING:
		return -1
	_restart_generations[index] += 1
	_signals[index] = SignalState.RESTARTING
	changed.emit()
	return _restart_generations[index]


func finish_restart(index: int, generation: int, online: bool) -> void:
	if _restart_generations[index] == generation and _signals[index] == SignalState.RESTARTING:
		set_online(index, online)


func can_control_door(index: int) -> bool:
	return CHANNELS[index].door != &"" and _signals[index] == SignalState.ONLINE


func door_state(index: int) -> Door:
	return _doors.get(CHANNELS[index].door, Door.CLOSED)


func toggle_door(index: int) -> void:
	if not can_control_door(index):
		return
	match door_state(index):
		Door.CLOSED:
			_set_door(index, Door.OPEN)
		Door.OPEN:
			_set_door(index, Door.CLOSED)


func toggle_lock(index: int) -> void:
	if not can_control_door(index):
		return
	match door_state(index):
		Door.CLOSED:
			_set_door(index, Door.LOCKED)
		Door.LOCKED:
			_set_door(index, Door.CLOSED)


func _set_door(index: int, state: Door) -> void:
	var door: StringName = CHANNELS[index].door
	_doors[door] = state
	changed.emit()
	door_actuated.emit(door, state)
