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
const ROOM_OUTLINES := {
	"generator": [Vector2(0.008, 0.165), Vector2(0.186, 0.165), Vector2(0.198, 0.561),
		Vector2(0.131, 0.631), Vector2(0.135, 0.738), Vector2(0.049, 0.772)],
	"pc": [Vector2(0.367, 0.454), Vector2(0.457, 0.454), Vector2(0.458, 0.548),
		Vector2(0.472, 0.552), Vector2(0.482, 0.627), Vector2(0.325, 0.627),
		Vector2(0.332, 0.595), Vector2(0.352, 0.580), Vector2(0.354, 0.560), Vector2(0.367, 0.550)],
	"desk": [Vector2(0.132, 0.632), Vector2(0.207, 0.566), Vector2(0.351, 0.557),
		Vector2(0.349, 0.579), Vector2(0.331, 0.594), Vector2(0.324, 0.629), Vector2(0.482, 0.629),
		Vector2(0.472, 0.568), Vector2(0.565, 0.563), Vector2(0.610, 0.629),
		Vector2(0.607, 0.656), Vector2(0.596, 0.658), Vector2(0.586, 0.894), Vector2(0.481, 0.894),
		Vector2(0.479, 0.657), Vector2(0.133, 0.657)],
	"break_room": [Vector2(0.607, 0.554), Vector2(0.810, 0.554), Vector2(0.832, 0.581),
		Vector2(0.829, 0.600), Vector2(0.820, 0.603), Vector2(0.810, 0.834),
		Vector2(0.607, 0.834), Vector2(0.605, 0.665)],
	"office_door": [Vector2(0.782, 0.162), Vector2(0.993, 0.162), Vector2(0.958, 0.765),
		Vector2(0.813, 0.771), Vector2(0.820, 0.603), Vector2(0.829, 0.600), Vector2(0.832, 0.581),
		Vector2(0.812, 0.553), Vector2(0.772, 0.551)],
}
## What the highlight draws where the hit area has to dodge a neighbour: the whole doorway or
## desk as one even shape, so the outline reads like a frame, not a traced cut-out.
const DISPLAY_OUTLINES := {
	"generator": [Vector2(0.010, 0.160), Vector2(0.200, 0.160), Vector2(0.197, 0.745), Vector2(0.062, 0.778)],
	"office_door": [Vector2(0.785, 0.160), Vector2(0.995, 0.160), Vector2(0.985, 0.772), Vector2(0.806, 0.772)],
	"desk": [Vector2(0.205, 0.566), Vector2(0.600, 0.563), Vector2(0.611, 0.630), Vector2(0.607, 0.657),
		Vector2(0.588, 0.660), Vector2(0.586, 0.894), Vector2(0.481, 0.894), Vector2(0.479, 0.660),
		Vector2(0.135, 0.660), Vector2(0.132, 0.633)],
}
const DESK_PC_OUTLINE := [Vector2(0.478, 0.226), Vector2(0.679, 0.226), Vector2(0.722, 0.417),
	Vector2(0.726, 0.695), Vector2(0.762, 0.727), Vector2(0.780, 0.931), Vector2(0.382, 0.931),
	Vector2(0.390, 0.725), Vector2(0.422, 0.694), Vector2(0.428, 0.372), Vector2(0.456, 0.362)]
const COUNTER_HIT_OUTLINE := [Vector2(0.611, 0.554), Vector2(0.636, 0.553), Vector2(0.636, 0.430),
	Vector2(0.646, 0.416), Vector2(0.668, 0.416), Vector2(0.677, 0.432), Vector2(0.676, 0.555),
	Vector2(0.810, 0.555), Vector2(0.832, 0.581), Vector2(0.829, 0.600),
	Vector2(0.820, 0.603), Vector2(0.810, 0.834), Vector2(0.607, 0.834), Vector2(0.605, 0.665)]
const INK := Color("#e3dbca")
const HIGHLIGHT_WIDTH := 1.6
## Corners of the traced outlines are rounded off so the highlight reads as one smooth shape.
const CORNER_RADIUS := 9.0

class Hotspot extends Button:
	var outline := PackedVector2Array()
	var visual_outline := PackedVector2Array()

	func _has_point(point: Vector2) -> bool:
		return outline.size() >= 3 and Geometry2D.is_point_in_polygon(point, outline)

	func fit_to_outline(points: PackedVector2Array, display_points: PackedVector2Array = PackedVector2Array()) -> void:
		outline.clear()
		visual_outline.clear()
		if points.size() < 3:
			hide()
			return
		var bounds := Rect2(points[0], Vector2.ZERO)
		for point in points:
			bounds = bounds.expand(point)
		TerminalUI.place(self, bounds.position.x, bounds.position.y, bounds.size.x, bounds.size.y)
		for point in points:
			outline.append(point - bounds.position)
		if display_points.is_empty():
			display_points = points
		for point in display_points:
			visual_outline.append(point - bounds.position)
		show()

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

var actions: Dictionary[String, Hotspot] = {}
var _picture: TextureRect
var _lens := ShaderMaterial.new()
var _status: Label
var _highlights: Control
var _pantry: PantryView
var _alert_colors: Dictionary[String, Color] = {}
var _counter_outline: Array
var _keyboard_mode := false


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
	_highlights = Control.new()
	_highlights.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_highlights)
	_highlights.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_highlights.draw.connect(_draw_highlights)
	var hotspots := Control.new()
	hotspots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hotspots)
	hotspots.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if overhead:
		actions["room"] = _add_hotspot(hotspots, L10n.t("Отойти от стола"), travel_requested.emit.bind("room"))
		actions["pc"] = _add_hotspot(hotspots, L10n.t("Сесть за компьютер"), sit_requested.emit)
	else:
		actions["generator"] = _add_hotspot(hotspots, L10n.t("Спуститься к генератору"), travel_requested.emit.bind("generator"))
		actions["generator"].set_meta("guide_target", "room/generator")
		actions["desk"] = _add_hotspot(hotspots, L10n.t("Осмотреть стол"), travel_requested.emit.bind("desk"))
		actions["office_door"] = _add_hotspot(hotspots, L10n.t("К двери"), travel_requested.emit.bind("office_door"))
		actions["break_room"] = _add_hotspot(hotspots, L10n.t("К запасам"), travel_requested.emit.bind("break_room"))
		actions["pc"] = _add_hotspot(hotspots, L10n.t("Сесть за компьютер"), sit_requested.emit)
	_status = TerminalUI.wrapped(hotspots, "", 15, true)
	_status.add_theme_color_override("font_outline_color", Color("#111512"))
	_status.add_theme_constant_override("outline_size", 6)
	_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_layout)
	_layout()
	set_process(not overhead)
	if not overhead:
		_pantry = PantryView.new()
		add_child(_pantry)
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


func _add_hotspot(parent: Control, caption: String, action: Callable) -> Hotspot:
	var hotspot := Hotspot.new()
	hotspot.accessibility_name = caption
	hotspot.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		hotspot.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	hotspot.pressed.connect(action)
	hotspot.mouse_entered.connect(_highlights.queue_redraw)
	hotspot.mouse_exited.connect(_highlights.queue_redraw)
	hotspot.focus_entered.connect(_highlights.queue_redraw)
	hotspot.focus_exited.connect(_highlights.queue_redraw)
	hotspot.button_down.connect(_highlights.queue_redraw)
	hotspot.button_up.connect(_highlights.queue_redraw)
	parent.add_child(hotspot)
	return hotspot


func _input(event: InputEvent) -> void:
	var keyboard_mode := _keyboard_mode
	if event is InputEventMouse or event is InputEventScreenTouch:
		keyboard_mode = false
	elif event.is_action_pressed("ui_focus_next") or event.is_action_pressed("ui_focus_prev") \
			or event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right") \
			or event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down"):
		keyboard_mode = true
	if _keyboard_mode != keyboard_mode:
		_keyboard_mode = keyboard_mode
		_highlights.queue_redraw()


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
	_pantry.show_stock(_lens, shop, PantryView.View.ROOM, _lens.get_shader_parameter("dimmed") == true)
	var machine := shop.equipment_status("machine") == "installed"
	var cooler := shop.equipment_status("cooler") == "installed"
	var base_outline: Array = COUNTER_HIT_OUTLINE
	var outline := base_outline.slice(0, 7)
	if machine:
		outline = [Vector2(0.611, 0.554), Vector2(0.623, 0.466), Vector2(0.631, 0.440),
			Vector2(0.656, 0.426), Vector2(0.689, 0.432), Vector2(0.699, 0.456), Vector2(0.699, 0.554)]
	if cooler:
		var top := 0.376 if shop.local_loaded.water > 0 else 0.442
		outline.append_array([Vector2(0.744, 0.554), Vector2(0.749, top), Vector2(0.788, top), Vector2(0.793, 0.555)])
	outline.append_array(base_outline.slice(7))
	if outline != _counter_outline:
		_counter_outline = outline
		_layout()


func update_room_status(power_out: bool, generator_ready: bool, threat: bool, knocked: bool, ringing: bool, generator_load: int) -> void:
	_lens.set_shader_parameter("dimmed", power_out)
	var high_load := generator_load >= NightTwo.GENERATOR_RESET_THRESHOLD
	_alert_colors["pc"] = TerminalUI.AMBER if ringing else INK
	if not overhead:
		_alert_colors["office_door"] = TerminalUI.RED if threat else (TerminalUI.AMBER if knocked else INK)
		_alert_colors["generator"] = TerminalUI.AMBER if generator_ready or high_load else INK
	if threat:
		_status.text = L10n.t("Шаги у двери диспетчерской.")
	elif ringing:
		_status.text = L10n.t("Звонит телефон.")
	elif generator_ready:
		_status.text = L10n.t("Питание отключилось. Генератор внизу.")
	elif knocked:
		_status.text = L10n.t("Стук у двери диспетчерской.")
	elif high_load:
		_status.text = L10n.t("Генератор под нагрузкой · %d%%.") % generator_load
	else:
		_status.text = ""
	_status.add_theme_color_override("font_color", TerminalUI.RED if threat else INK)
	_highlights.queue_redraw()


func _layout() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var safe := usable_rect if usable_rect.has_area() else Rect2(Vector2.ZERO, size)
	var bounds := safe.grow(-19)
	var aspect := maxf(size.x / size.y, 1.26)
	_lens.set_shader_parameter("output_aspect", aspect)
	var crop := Vector2(minf(aspect / 1.6, 1.0), minf(1.6 / aspect, 1.0))
	if overhead:
		actions.room.fit_to_outline(_corners(Rect2(bounds.position.x, bounds.end.y - 44, 48, 44)))
		_fit_to_art(actions.pc, DESK_PC_OUTLINE, crop, safe)
	else:
		for id: String in actions:
			var outline: Array = _counter_outline if id == "break_room" and not _counter_outline.is_empty() else ROOM_OUTLINES[id]
			var display_outline: Array = ROOM_OUTLINES.break_room if id == "break_room" else DISPLAY_OUTLINES.get(id, outline)
			_fit_to_art(actions[id], outline, crop, safe, display_outline)
	TerminalUI.place(_status, bounds.position.x, bounds.end.y - (86.0 if overhead else 50.0),
		bounds.size.x, 42.0)
	_highlights.queue_redraw()


func _fit_to_art(hotspot: Hotspot, outline: Array, crop: Vector2, safe: Rect2, display_outline: Array = []) -> void:
	if display_outline.is_empty():
		display_outline = outline
	var projected := PackedVector2Array()
	for uv: Vector2 in outline:
		projected.append(((uv - Vector2(0.5, 0.5)) / crop + Vector2(0.5, 0.5)) * size)
	var clipped := Geometry2D.intersect_polygons(projected, _corners(safe))
	var display_projected := PackedVector2Array()
	for uv: Vector2 in display_outline:
		display_projected.append(((uv - Vector2(0.5, 0.5)) / crop + Vector2(0.5, 0.5)) * size)
	# The highlight traces the art itself, so only the view edge (not a notch-sized safe area)
	# may trim it; otherwise a hotspot near a cutout gets a straight, cut-off side.
	var display_clipped := Geometry2D.intersect_polygons(display_projected,
		_corners(Rect2(Vector2.ZERO, size).grow(-HIGHLIGHT_WIDTH)))
	hotspot.fit_to_outline(clipped[0] if not clipped.is_empty() else PackedVector2Array(),
		display_clipped[0] if not display_clipped.is_empty() else PackedVector2Array())


## Lit on hover with a mouse, on focus with keys, and only while a finger holds it on touch screens
## (a finger leaves an emulated hover behind after every tap, so hover means nothing there).
func is_highlighted(id: String) -> bool:
	var hotspot: Hotspot = actions.get(id)
	if hotspot == null or not hotspot.visible or hotspot.disabled:
		return false
	if _keyboard_mode:
		return hotspot.has_focus()
	if TouchUI.active():
		return hotspot.is_pressed() or hotspot.get_draw_mode() == BaseButton.DRAW_PRESSED
	return hotspot.is_hovered()


## Each corner of `points` becomes a short curve (quadratic, through the corner's neighbourhood),
## its size limited to a third of the shorter neighbouring edge so small notches stay intact.
static func rounded_outline(points: PackedVector2Array, radius: float) -> PackedVector2Array:
	var count := points.size()
	var result := PackedVector2Array()
	for index in count:
		var corner := points[index]
		var before := points[(index - 1 + count) % count]
		var after := points[(index + 1) % count]
		var r := minf(radius, minf(corner.distance_to(before), corner.distance_to(after)) / 3.0)
		if r < 0.5:
			result.append(corner)
			continue
		var from := corner.move_toward(before, r)
		var to := corner.move_toward(after, r)
		for step in 6:
			var t := step / 5.0
			result.append(from.lerp(corner, t).lerp(corner.lerp(to, t), t))
	return result


func _corners(rect: Rect2) -> PackedVector2Array:
	return PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y),
		rect.end, Vector2(rect.position.x, rect.end.y)])


func _draw_highlights() -> void:
	for id: String in actions:
		var hotspot := actions[id]
		if not hotspot.visible or hotspot.disabled:
			continue
		var accent: Color = _alert_colors.get(id, INK)
		if is_highlighted(id) and hotspot.visual_outline.size() >= 3:
			var points := PackedVector2Array()
			for point in rounded_outline(hotspot.visual_outline, CORNER_RADIUS):
				points.append(point + hotspot.position)
			_highlights.draw_colored_polygon(points, Color(accent, 0.08))
			var ring := points.duplicate()
			ring.append(points[0])
			# A soft halo under a thin crisp line: an even glow along the whole shape.
			_highlights.draw_polyline(ring, Color(accent, 0.10), HIGHLIGHT_WIDTH * 4.0, true)
			_highlights.draw_polyline(ring, Color(accent, 0.62), HIGHLIGHT_WIDTH, true)
		if id == "room":
			var center := hotspot.position + hotspot.size * 0.5
			_highlights.draw_polyline(PackedVector2Array([center + Vector2(4, -7), center + Vector2(-4, 0),
				center + Vector2(4, 7)]), Color(INK, 0.9), 1.8, true)
