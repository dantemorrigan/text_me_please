class_name DispatchRoomView
extends Control

signal travel_requested(destination: String)
signal sit_requested

const ROOM_ART := preload("res://assets/terminal/room/dispatch_room.jpg")
const ROOM_OPEN_ART := preload("res://assets/terminal/room/dispatch_room_open.jpg")
const ROOM_LOCKED_ART := preload("res://assets/terminal/room/dispatch_room_locked.jpg")
const ROOM_STOCK := preload("res://assets/terminal/room/dispatch_room_stock.webp")
const ROOM_STOCK_REGION := Vector4(701.0, 299.0, 176.0, 100.0)
const DESK_ART := preload("res://assets/terminal/room/dispatch_desk_overhead.jpg")
const VHS := preload("res://scenes/terminal/peephole.gdshader")
const CLOCK_DIAL := Vector4(0.541, 0.210, 0.023, 0.038)
const ROOM_ANCHORS := {
	"generator": Vector2(0.122, 0.48),
	"pc": Vector2(0.410, 0.64),
	"desk": Vector2(0.409, 0.76),
	"break_room": Vector2(0.696, 0.61),
	"office_door": Vector2(0.874, 0.37),
}
const INK := Color("#e3dbca")

var overhead := false
var focus_destination := "pc"
var session: DispatchSession
var shift_clock: Timer
var shop: ShopAccount
var surveillance: SurveillanceSystem
var usable_rect: Rect2:
	set(value):
		usable_rect = value
		if is_node_ready():
			_layout()

var actions: Dictionary[String, Button] = {}
var _picture: TextureRect
var _lens := ShaderMaterial.new()
var _status: Label


func _ready() -> void:
	clip_contents = true
	_lens.shader = VHS
	_lens.set_shader_parameter("peephole", false)
	_lens.set_shader_parameter("room_light", Vector4(0.75, 0.47, 0.24, 0.40) if overhead else Vector4(0.52, 0.54, 0.38, 0.59))
	if not overhead:
		_lens.set_shader_parameter("emergency_light", Vector4(0.079, 0.34, 0.079, 0.17))
	_picture = TextureRect.new()
	_picture.texture = DESK_ART if overhead else ROOM_ART
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.material = _lens
	add_child(_picture)
	_picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var hotspots := Control.new()
	hotspots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hotspots)
	hotspots.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if overhead:
		actions["room"] = OfficeDoorView.room_action(hotspots, "Отойти от стола", travel_requested.emit.bind("room"))
		actions["pc"] = OfficeDoorView.room_action(hotspots, "Сесть за компьютер", sit_requested.emit)
	else:
		actions["generator"] = OfficeDoorView.room_action(hotspots, "Спуститься к генератору", travel_requested.emit.bind("generator"))
		actions["generator"].set_meta("guide_target", "room/generator")
		actions["pc"] = OfficeDoorView.room_action(hotspots, "Сесть за компьютер", sit_requested.emit)
		actions["desk"] = OfficeDoorView.room_action(hotspots, "Осмотреть стол", travel_requested.emit.bind("desk"))
		actions["break_room"] = OfficeDoorView.room_action(hotspots, "К запасам", travel_requested.emit.bind("break_room"))
		actions["office_door"] = OfficeDoorView.room_action(hotspots, "К двери", travel_requested.emit.bind("office_door"))
	_status = TerminalUI.wrapped(hotspots, "", 15, true)
	_status.add_theme_color_override("font_outline_color", Color("#111512"))
	_status.add_theme_constant_override("outline_size", 6)
	_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_layout)
	_layout()
	set_process(not overhead)
	if not overhead:
		_lens.set_shader_parameter("wall_clock_face", CLOCK_DIAL)
		_lens.set_shader_parameter("stock_atlas", ROOM_STOCK)
		_lens.set_shader_parameter("stock_region", ROOM_STOCK_REGION)
		shop.changed.connect(_refresh_scene)
		surveillance.changed.connect(_refresh_scene)
		_refresh_scene()
		_process(0.0)
	var focus: Button = actions.get(focus_destination, actions.pc)
	focus.grab_focus()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.23).set_trans(Tween.TRANS_SINE)


func _process(_delta: float) -> void:
	var progress := 0.0
	if not shift_clock.is_stopped() and not shift_clock.paused:
		progress = 1.0 - shift_clock.time_left / shift_clock.wait_time
	_lens.set_shader_parameter("wall_clock_minutes", float(session.minute) + clampf(progress, 0.0, 1.0))


func _refresh_scene() -> void:
	match surveillance.door_state(OfficeDoorView.CHANNEL):
		SurveillanceSystem.Door.OPEN:
			_picture.texture = ROOM_OPEN_ART
		SurveillanceSystem.Door.LOCKED:
			_picture.texture = ROOM_LOCKED_ART
		_:
			_picture.texture = ROOM_ART
	_lens.set_shader_parameter("visible_stock", ShiftActivity.stock_counts(shop))


func update_room_status(power_out: bool, generator_ready: bool, threat: bool, knocked: bool, ringing: bool) -> void:
	_lens.set_shader_parameter("dimmed", power_out)
	TerminalUI.emphasis(actions.pc, TerminalUI.AMBER if ringing else INK)
	if not overhead:
		TerminalUI.emphasis(actions.office_door, TerminalUI.RED if threat else (TerminalUI.AMBER if knocked else INK))
		TerminalUI.emphasis(actions.generator, TerminalUI.AMBER if generator_ready else INK)
	if threat:
		_status.text = "Шаги у двери диспетчерской."
	elif ringing:
		_status.text = "Звонит телефон."
	elif generator_ready:
		_status.text = "Питание отключилось. Генератор внизу."
	elif knocked:
		_status.text = "Стук у двери диспетчерской."
	else:
		_status.text = ""
	_status.add_theme_color_override("font_color", TerminalUI.RED if threat else INK)


func _layout() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var bounds := (usable_rect if usable_rect.has_area() else Rect2(Vector2.ZERO, size)).grow(-19)
	var aspect := size.x / size.y
	_lens.set_shader_parameter("output_aspect", aspect)
	if overhead:
		_place(actions.room, Vector2(bounds.position.x, bounds.end.y - 22), bounds, 0.0)
		_place(actions.pc, Vector2(bounds.end.x, bounds.end.y - 22), bounds, 1.0)
	else:
		var crop := Vector2(minf(aspect / 1.6, 1.0), minf(1.6 / aspect, 1.0))
		for id: String in actions:
			var point: Vector2 = ((ROOM_ANCHORS[id] - Vector2(0.5, 0.5)) / crop + Vector2(0.5, 0.5)) * size
			_place(actions[id], point, bounds, 0.5)
	TerminalUI.place(_status, bounds.position.x, bounds.end.y - (86.0 if overhead else 50.0),
		bounds.size.x, 42.0)


func _place(button: Button, point: Vector2, bounds: Rect2, align: float) -> void:
	var minimum := button.get_combined_minimum_size()
	button.size = minimum
	button.position = (point - minimum * Vector2(align, 0.5)).clamp(bounds.position, bounds.end - minimum)
