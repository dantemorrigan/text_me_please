class_name ShiftActivity
extends Control

signal completed
signal cue(id: String)
signal motion_changed(active: bool)
signal return_requested

const ROOM := "res://assets/terminal/room/"
const LIQUID_ATLAS := preload("res://assets/terminal/room/break_liquid.webp")
const STOCK_ATLAS := preload("res://assets/terminal/room/break_stock.webp")
const STOCK_REGION := Vector4(511.0, 324.0, 458.0, 259.0)
const VHS := preload("res://scenes/terminal/peephole.gdshader")
const COFFEE_LOW := 0.67
const COFFEE_HIGH := 0.87
const GENERATOR_LOW := 0.40
const GENERATOR_HIGH := 0.73
const VISIBLE_STOCK_LIMIT := 3
const BEIGE := Color("#e3dbca")

var night: NightOne
var generator := false
var usable_rect: Rect2:
	set(value):
		usable_rect = value
		if is_node_ready():
			_layout()
var _picture: TextureRect
var _surface := ShaderMaterial.new()
var _hotspots: Control
var _visual: Control
var _choices: Array[Button] = []
var _back: Button
var _action: Button
var _drink: Button
var _status: Label
var _shade: ColorRect
var _in_coffee := false
var _local_coffee := false
var _level := 0.0
var _starter_stage := 0
var _moving := false
var _busy := false
var _spilled := false
var _overflowed := false
var _feedback := ""
var _pour_age := 0.0
var _art := ""


func _ready() -> void:
	clip_contents = true
	_surface.shader = VHS
	_surface.set_shader_parameter("peephole", false)
	_surface.set_shader_parameter("stock_atlas", STOCK_ATLAS)
	_surface.set_shader_parameter("stock_region", STOCK_REGION)
	_surface.set_shader_parameter("coffee_atlas", LIQUID_ATLAS)
	_picture = TextureRect.new()
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.material = _surface
	add_child(_picture)
	_picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_visual = Control.new()
	_visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_visual)
	_visual.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_visual.draw.connect(_draw_instruments)
	_hotspots = Control.new()
	_hotspots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hotspots)
	_hotspots.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_status = TerminalUI.wrapped(_hotspots, "", 15, true)
	_status.add_theme_color_override("font_color", BEIGE)
	_status.add_theme_color_override("font_outline_color", Color("#141316"))
	_status.add_theme_constant_override("outline_size", 6)
	_shade = ColorRect.new()
	_shade.color = Color(0.016, 0.016, 0.019, 0.0)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shade)
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for choice in [
		["К термосу", _approach_coffee.bind(false)],
		["К кофемашине", _approach_coffee.bind(true)],
		["Выпить воду", _use_supply.bind(0, false)],
		["Налить из кулера", _use_supply.bind(0, true)],
		["Перекусить", _use_supply.bind(2, false)],
	]:
		_choices.append(OfficeDoorView.room_action(_hotspots, choice[0], choice[1]))
	_action = OfficeDoorView.room_action(_hotspots, "", _operate)
	_drink = OfficeDoorView.room_action(_hotspots, "Выпить кофе", _drink_coffee)
	_back = OfficeDoorView.room_action(_hotspots, "В каморку", go_back)
	resized.connect(_layout)
	night.presentation_changed.connect(_refresh)
	night.shop.changed.connect(_refresh)
	night.surveillance.changed.connect(_refresh)
	if night is NightTwo:
		(night as NightTwo).power_changed.connect(_refresh)
	set_process(false)
	_refresh()
	_back.grab_focus()
	_reveal()


func _reveal() -> void:
	_shade.color.a = 1.0
	var reveal := create_tween().set_trans(Tween.TRANS_SINE)
	reveal.tween_property(_shade, "color:a", 0.0, 0.31)


func _present_art(name: String) -> void:
	if _art == name:
		return
	_art = name
	_picture.texture = load(ROOM + name + ".jpg") as Texture2D
	_surface.set_shader_parameter("fill_cup", _in_coffee)
	_surface.set_shader_parameter("machine_coffee", _in_coffee and _local_coffee)
	var beam := Vector4(0.27, 0.57, 0.43, 0.49)
	if generator:
		beam = Vector4(0.48, 0.49, 0.49, 0.50)
	elif _in_coffee:
		beam = Vector4(0.42, 0.52, 0.41, 0.55)
	_surface.set_shader_parameter("room_light", beam)
	_surface.set_shader_parameter("emergency_light", Vector4(0.72, 0.64, 0.30, 0.31) if generator else Vector4.ZERO)
	_layout()


func _usable(index: int, local: bool) -> bool:
	var supply: Dictionary = NightOne.SUPPLIES[index]
	var stock: int = night.shop.local_available(supply.id) if local else night.shop.inventory[supply.id]
	return not night.session.is_ended() and stock > 0 and night.stamina[supply.need] < 100.0


static func stock_counts(account: ShopAccount) -> Vector2i:
	return Vector2i(mini(account.inventory.water, VISIBLE_STOCK_LIMIT), mini(account.inventory.food, VISIBLE_STOCK_LIMIT))


func _refresh() -> void:
	var dark := night is NightTwo and (night as NightTwo).outage
	_surface.set_shader_parameter("dimmed", dark and not generator)
	if dark and _in_coffee and _local_coffee and _moving:
		_set_motion(false)
		_level = 0.0
	if generator:
		_present_art("generator_room")
	elif _in_coffee:
		_present_art("break_machine_empty" if _local_coffee else "break_coffee_empty")
	else:
		match night.surveillance.door_state(OfficeDoorView.CHANNEL):
			SurveillanceSystem.Door.OPEN:
				_present_art("break_corner_open")
			SurveillanceSystem.Door.LOCKED:
				_present_art("break_corner_locked")
			_:
				_present_art("break_corner")
	var water: int = night.shop.inventory.water
	var sandwiches: int = night.shop.inventory.food
	_surface.set_shader_parameter("visible_stock", stock_counts(night.shop) if not generator and not _in_coffee else Vector2i.ZERO)
	for button in _choices:
		button.visible = not generator and not _in_coffee
	_choices[1].visible = _choices[1].visible and night.shop.equipment_status("machine") == "installed"
	_choices[1].disabled = _busy or dark
	_choices[0].disabled = _busy
	_choices[2].visible = _choices[2].visible and water > 0
	_choices[2].disabled = _busy or not _usable(0, false)
	_choices[3].visible = _choices[3].visible and night.shop.equipment_status("cooler") == "installed"
	_choices[3].disabled = _busy or not _usable(0, true)
	_choices[4].visible = _choices[4].visible and sandwiches > 0
	_choices[4].disabled = _busy or not _usable(2, false)
	_choices[2].text = "Выпить воду · %d" % water
	_choices[3].text = "Вода из кулера · %d" % night.shop.local_available("water")
	_choices[4].text = "Перекусить · %d" % sandwiches
	_back.text = "Отойти от кружки" if _in_coffee else ("Подняться в каморку" if generator else "В каморку")
	_back.disabled = _busy
	_drink.visible = _in_coffee
	_drink.disabled = _busy or _moving or not _coffee_ready() or not _usable(1, _local_coffee)
	_action.visible = generator or (_in_coffee and (not _coffee_ready() or _moving))
	_action.disabled = _busy
	_status.text = _feedback
	if generator:
		_refresh_starter()
	elif _in_coffee:
		_refresh_coffee(dark)
	elif _feedback.is_empty():
		_status.text = "Бодрость %d%% · Сытость %d%% · Жажда %d%%" % [
			roundi(night.stamina.awake), roundi(night.stamina.full), roundi(100.0 - night.stamina.thirst)]
	_surface.set_shader_parameter("cup_level", _level)
	_surface.set_shader_parameter("cup_overflow", _in_coffee and _overflowed)
	_surface.set_shader_parameter("pour_progress", clampf(_pour_age / 0.14, 0.0, 1.0) if _in_coffee and _moving else 0.0)
	_layout()
	_visual.queue_redraw()


func _refresh_starter() -> void:
	var power := night as NightTwo
	var needs_start := power != null and power.outage and power.recovery_at == -1
	_action.visible = needs_start
	if not needs_start:
		if _moving:
			_set_motion(false)
		_starter_stage = 0
		_level = 0.0
		_feedback = ""
		_status.text = "Генератор запускается. Питание восстанавливается." if power != null and power.recovery_at != -1 else "Генератор в норме."
		return
	match _starter_stage:
		0:
			_status.text = "Отключи нагрузку перед запуском."
			_action.text = "Отключить нагрузку"
		1:
			_status.text = _feedback
			if _status.text.is_empty():
				_status.text = "Зафиксируй обороты в отмеченной зоне." if _moving else "Раскрути стартер."
			_action.text = "Зафиксировать обороты" if _moving else "Запустить стартер"
		2:
			_status.text = "Обороты стабилизировались."
			_action.text = "Вернуть нагрузку"


func _refresh_coffee(dark: bool) -> void:
	if _busy:
		_status.text = "Глоток горячего кофе."
	elif _local_coffee and dark:
		_status.text = "Кофемашина без питания."
	elif not _usable(1, _local_coffee):
		var stock: int = night.shop.local_available("coffee") if _local_coffee else night.shop.inventory.coffee
		_status.text = "Кофе закончился." if stock <= 0 else "Ты пока не хочешь кофе."
	elif _moving:
		_status.text = "Кофемашина готовит порцию." if _local_coffee else "Останови струю, когда уровень войдёт в отмеченную зону."
	elif _overflowed:
		_status.text = "Кофе пролился. Вытри стол и попробуй снова."
	elif _spilled:
		_status.text = "Кружка слишком полная. Вылей кофе и попробуй снова."
	elif _coffee_ready():
		_status.text = "Кофе готов."
	else:
		_status.text = "Налей кофе до отметки."
	var start := "Сварить кофе" if _local_coffee else "Налить кофе"
	if _spilled:
		_action.text = "Вытереть стол" if _overflowed else "Вылить кофе"
	else:
		_action.text = "Остановить струю" if _moving else ("Кофе налит" if _coffee_ready() else start)
	_action.disabled = _busy or (not _moving and (_coffee_ready() or not _usable(1, _local_coffee) or (_local_coffee and dark)))


func _approach_coffee(local: bool) -> void:
	_in_coffee = true
	_local_coffee = local
	_level = 0.0
	_spilled = false
	_overflowed = false
	_feedback = ""
	_refresh()
	if not _action.disabled:
		_action.grab_focus()
	else:
		_back.grab_focus()
	_reveal()


func _coffee_ready() -> bool:
	return _level >= COFFEE_LOW and _level <= COFFEE_HIGH


func _operate() -> void:
	if _action.disabled or not _action.visible:
		return
	if generator:
		match _starter_stage:
			0:
				_starter_stage = 1
				cue.emit("relay_tick")
			1:
				if _moving:
					_set_motion(false)
					if _level >= GENERATOR_LOW and _level <= GENERATOR_HIGH:
						_starter_stage = 2
						cue.emit("latch")
					else:
						_feedback = "Обороты вне отмеченной зоны. Запусти стартер ещё раз."
				else:
					_level = 0.0
					_feedback = ""
					_set_motion(true)
			2:
				cue.emit("relay_tick")
				completed.emit()
				return
	elif _spilled:
		_level = 0.0
		_spilled = false
		_overflowed = false
	else:
		_set_motion(not _moving)
		_spilled = not _moving and _level > COFFEE_HIGH
	_refresh()
	if _in_coffee and not _drink.disabled:
		_drink.grab_focus()


func _process(delta: float) -> void:
	if _in_coffee:
		_pour_age += delta
	_level = fposmod(_level + delta * 0.52, 1.0) if generator else minf(1.0, _level + delta * (0.6 if _local_coffee else 0.31))
	if _in_coffee and _local_coffee and _level >= 0.77:
		_level = 0.77
		_set_motion(false)
		_refresh()
		_drink.grab_focus()
		return
	elif _in_coffee and _level >= 1.0:
		_spilled = true
		_overflowed = true
		_set_motion(false)
		cue.emit("spill")
	_refresh()


func _set_motion(active: bool) -> void:
	_moving = active
	if active:
		_pour_age = 0.0
	set_process(active)
	motion_changed.emit(active)


func _drink_coffee() -> void:
	if not _drink.disabled:
		_use_supply(1, _local_coffee)


func _use_supply(index: int, local: bool) -> void:
	if _busy:
		return
	_busy = true
	if not night.use_supply(index, local):
		_busy = false
		_refresh()
		return
	_feedback = "Глоток воды." if index == 0 else "Быстрый перекус."
	_refresh()
	var motion := create_tween().set_trans(Tween.TRANS_SINE)
	var focus_points := [Vector2(0.55, 0.60), Vector2(0.493, 0.61), Vector2(0.78, 0.70)]
	_picture.pivot_offset = _point(focus_points[index])
	motion.tween_property(_picture, "scale", Vector2(1.10, 1.10), 0.24)
	motion.parallel().tween_property(_shade, "color:a", 0.72, 0.23)
	motion.tween_interval(0.32)
	motion.tween_callback(func() -> void:
		_busy = false
		_level = 0.0
		_refresh()
		_back.grab_focus()
	)
	motion.tween_property(_picture, "scale", Vector2.ONE, 0.25)
	motion.parallel().tween_property(_shade, "color:a", 0.0, 0.25)


func go_back() -> void:
	if _busy:
		return
	if not _in_coffee:
		return_requested.emit()
		return
	_set_motion(false)
	_in_coffee = false
	_level = 0.0
	_feedback = ""
	_refresh()
	_back.grab_focus()
	_reveal()


func _layout() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	_surface.set_shader_parameter("output_aspect", size.x / size.y)
	var bounds := (usable_rect if usable_rect.has_area() else Rect2(Vector2.ZERO, size)).grow(-20)
	_anchor(_back, bounds.end - Vector2(0, 20), bounds, 1.0)
	var caption_width := maxf(200.0, _back.position.x - bounds.position.x - 14)
	TerminalUI.place(_status, bounds.position.x, bounds.end.y - 52.0, caption_width, 52.0)
	if generator:
		_anchor(_action, _point(Vector2(0.68, 0.81)) - Vector2(12, 0), bounds, 1.0)
	elif _in_coffee:
		_anchor(_action, _point(Vector2(0.51, 0.28)) + Vector2(28, 0), bounds)
		_anchor(_drink, _point(Vector2(0.66, 0.62)) + Vector2(12, 15), bounds)
	else:
		_anchor(_choices[0], _point(Vector2(0.30, 0.55)) - Vector2(16, 0), bounds, 1.0)
		_anchor(_choices[1], _point(Vector2(0.30, 0.55)) + Vector2(-16, 44), bounds, 1.0)
		_anchor(_choices[2], _point(Vector2(0.57, 0.49)) - Vector2(8, 7), bounds, 0.5)
		_anchor(_choices[3], _point(Vector2(0.57, 0.49)) + Vector2(-8, 35), bounds, 0.5)
		_anchor(_choices[4], _point(Vector2(0.79, 0.685)), bounds, 0.5)
	_visual.queue_redraw()


func _anchor(button: Button, point: Vector2, bounds: Rect2, align: float = 0.0) -> void:
	var minimum := button.get_combined_minimum_size()
	button.size = minimum
	button.position = (point - minimum * Vector2(align, 0.5)).clamp(bounds.position, bounds.end - minimum)


func _point(uv: Vector2) -> Vector2:
	var output_aspect := size.x / maxf(size.y, 1.0)
	var crop := Vector2(minf(output_aspect / 1.6, 1.0), minf(1.6 / output_aspect, 1.0))
	return ((uv - Vector2(0.5, 0.5)) / crop + Vector2(0.5, 0.5)) * size


func _draw_instruments() -> void:
	if generator:
		if _starter_stage == 0:
			return
		for index in range(9):
			var fraction := index / 8.0
			var mark := _point(Vector2(0.642 + index * 0.0187, 0.659))
			var target := fraction >= GENERATOR_LOW and fraction <= GENERATOR_HIGH
			var active := fraction <= _level
			var ink := Color("#cbe2ba") if target else Color("#d99761")
			_visual.draw_rect(Rect2(mark - Vector2(3, 8), Vector2(6, 15)), ink if active else Color(ink, 0.32))
	elif _in_coffee and not _busy:
		var top := _point(Vector2(0.389, 0.525))
		var bottom := _point(Vector2(0.389, 0.775))
		_visual.draw_line(top, bottom, Color("#34302b"), 5, true)
		_visual.draw_line(bottom.lerp(top, COFFEE_LOW), bottom.lerp(top, COFFEE_HIGH), Color("#a5b994"), 5, true)
		if _level > 0.0:
			var pointer := bottom.lerp(top, _level)
			_visual.draw_line(pointer - Vector2(7, 0), pointer + Vector2(7, 0), Color("#e4c8a0"), 2, true)
