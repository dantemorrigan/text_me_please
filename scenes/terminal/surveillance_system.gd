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
const COURIER_FEED := FEED_PATH + "cam_01_courier"

var selected := 0
var doors_without_power := false
var emergency_doors := false
var lock_is_cooling: Callable
var _signals: Array[SignalState] = [SignalState.ONLINE, SignalState.ONLINE, SignalState.ONLINE]
var _restart_generations: Array[int] = [0, 0, 0]
var _replacement_feeds: Dictionary[int, Texture2D] = {}
var _replacement_videos: Dictionary[int, VideoStream] = {}
var _feed_images: Dictionary[String, Texture2D] = {}
var _feed_videos: Dictionary[String, VideoStream] = {}
var _doors: Dictionary[StringName, Door] = {&"street": Door.CLOSED, &"office": Door.CLOSED}
var holding_office_latch := false


func snapshot() -> Dictionary:
	var saved_doors := _doors.duplicate()
	if holding_office_latch:
		saved_doors[&"office"] = Door.CLOSED
	return {"selected": selected, "signals": _signals, "doors": saved_doors}


func restore(data: Dictionary) -> void:
	selected = clampi(int(data.selected), 0, CHANNELS.size() - 1)
	for index in range(_signals.size()):
		# An interrupted restart will be started again after the monitor is bound.
		_signals[index] = SignalState.OFFLINE if data.signals[index] == SignalState.RESTARTING else data.signals[index]
	_doors.assign(data.doors)
	holding_office_latch = false


func channel(index: int) -> Dictionary:
	return CHANNELS[index]


func select(index: int) -> void:
	if index >= 0 and index < CHANNELS.size() and index != selected:
		selected = index
		changed.emit()


func signal_state(index: int) -> SignalState:
	return _signals[index]


func feed(index: int, courier_waiting: bool = false) -> Texture2D:
	if _replacement_feeds.has(index):
		return _replacement_feeds[index]
	var path := _feed_image_path(index, courier_waiting)
	if not _feed_images.has(path):
		_feed_images[path] = load(path) as Texture2D
	return _feed_images[path]


func feed_video(index: int, courier_waiting: bool = false) -> VideoStream:
	if _replacement_feeds.has(index):
		return _replacement_videos.get(index)
	var path := _feed_image_path(index, courier_waiting).get_basename() + ".ogv"
	if not _feed_videos.has(path):
		_feed_videos[path] = load(path) as VideoStream if ResourceLoader.exists(path) else null
	return _feed_videos[path]


func _feed_image_path(index: int, courier_waiting: bool) -> String:
	if index == 0 and courier_waiting:
		return COURIER_FEED + ".png"
	return FEED_PATH + str(CHANNELS[index].feed)


func set_feed(index: int, image: Texture2D, video: VideoStream = null) -> void:
	if index < 0 or index >= CHANNELS.size():
		return
	if image == null:
		_replacement_feeds.erase(index)
		_replacement_videos.erase(index)
	else:
		_replacement_feeds[index] = image
		_replacement_videos[index] = video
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
	return CHANNELS[index].door != &"" and not doors_without_power \
		and (_signals[index] == SignalState.ONLINE or emergency_doors)


func door_state(index: int) -> Door:
	return _doors.get(CHANNELS[index].door, Door.CLOSED)


func can_engage_lock(index: int) -> bool:
	return CHANNELS[index].door != &"" and (not lock_is_cooling.is_valid() or not lock_is_cooling.call(index))


func powered_lock_engaged(index: int) -> bool:
	return door_state(index) == Door.LOCKED and (index != 1 or not holding_office_latch)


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
	_toggle_local_lock(index)


func close_office_from_inside() -> void:
	if door_state(1) == Door.OPEN:
		_set_door(1, Door.CLOSED)


func force_door(index: int, state: Door) -> void:
	if CHANNELS[index].door != &"" and door_state(index) != state:
		_set_door(index, state)


func toggle_office_lock_from_inside() -> void:
	match door_state(1):
		Door.CLOSED:
			holding_office_latch = true
			_set_door(1, Door.LOCKED)
		Door.LOCKED:
			_set_door(1, Door.CLOSED)


func release_office_latch() -> void:
	if holding_office_latch:
		_set_door(1, Door.CLOSED)


func _toggle_local_lock(index: int) -> void:
	match door_state(index):
		Door.CLOSED:
			if can_engage_lock(index):
				_set_door(index, Door.LOCKED)
		Door.LOCKED:
			_set_door(index, Door.CLOSED)


func _set_door(index: int, state: Door) -> void:
	var door: StringName = CHANNELS[index].door
	if door == &"office" and state != Door.LOCKED:
		holding_office_latch = false
	_doors[door] = state
	changed.emit()
	door_actuated.emit(door, state)
