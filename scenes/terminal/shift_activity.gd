class_name ShiftActivity
extends Control

signal completed
signal practice_advanced
signal cue(id: String)
signal motion_changed(active: bool)
signal return_requested

const ROOM := "res://assets/terminal/room/"
const ROOM_TEXTURES := {
	"break_corner": preload("res://assets/terminal/room/break_corner.jpg"),
	"break_corner_locked": preload("res://assets/terminal/room/break_corner_locked.jpg"),
	"break_corner_open": preload("res://assets/terminal/room/break_corner_open.jpg"),
	"break_coffee_empty": preload("res://assets/terminal/room/break_coffee_empty.jpg"),
	"break_machine_empty": preload("res://assets/terminal/room/break_machine_empty.jpg"),
	"generator_room": preload("res://assets/terminal/room/generator_room.jpg"),
}
const LIQUID_ATLAS := preload("res://assets/terminal/room/break_liquid.webp")
const STOCK_ATLAS := preload("res://assets/terminal/room/break_stock.webp")
const STOCK_REGION := Vector4(511.0, 324.0, 458.0, 259.0)
const VHS := preload("res://scenes/terminal/peephole.gdshader")
const COFFEE_LOW := 0.67
const COFFEE_HIGH := 0.87
const MACHINE_FILL := 0.77
const MACHINE_BREW_RATE := 0.09
const COFFEE_POUR_RATE := 0.22
const GENERATOR_LOW := 0.50
const GENERATOR_HIGH := 0.75
const VISIBLE_STOCK_LIMIT := 3
const BEIGE := Color("#e3dbca")

const DesktopKeys := preload("res://scenes/terminal/desktop/desktop_keys.gd")

var night: NightOne
var pantry: PantryView
var generator := false
var generator_practice := false
var practice_load_reset := false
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
var _pantry: PantryView
var _needs: NeedsMeter
var _cupboard_button: Button
var _ready_coffee: Button
var _reload_coffee: Button
var _reload_water: Button
var _back: Button
var _action: Button
var _drink: Button
var _status: Label
var _load_panel: PanelContainer
var _load_readout: Label
var _load_bar: ProgressBar
var _load_fill: StyleBoxFlat
var _load_note: Label
var _load_reset: Button
var _shade: ColorRect
var _in_coffee := false
var _in_cupboard := false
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
		[L10n.t("К термосу"), _approach_coffee.bind(false)],
		[L10n.t("К кофемашине"), _approach_coffee.bind(true)],
		[L10n.t("Выпить воду"), _use_supply.bind(0, false)],
		[L10n.t("Налить из кулера"), _use_supply.bind(0, true)],
		[L10n.t("Перекусить"), _use_supply.bind(2, false)],
	]:
		_choices.append(OfficeDoorView.room_action(_hotspots, choice[0], choice[1]))
	if not generator:
		if is_instance_valid(pantry):
			_pantry = pantry
		else:
			_pantry = PantryView.new()
			add_child(_pantry)
		_needs = NeedsMeter.new()
		_hotspots.add_child(_needs)
		_cupboard_button = OfficeDoorView.room_action(_hotspots, L10n.t("Открыть шкафчик"), _open_cupboard)
		_ready_coffee = OfficeDoorView.room_action(_hotspots, L10n.t("Выпить готовый кофе"), _use_supply.bind(1, false))
		_reload_water = OfficeDoorView.room_action(_hotspots, L10n.t("Заменить бутыль"), _refill.bind("water"))
		_reload_coffee = OfficeDoorView.room_action(_hotspots, L10n.t("Засыпать зёрна"), _refill.bind("coffee"))
	_action = OfficeDoorView.room_action(_hotspots, "", _operate)
	DesktopKeys.tag(_action, "room_action")
	_drink = OfficeDoorView.room_action(_hotspots, L10n.t("Выпить кофе"), _drink_coffee)
	_back = OfficeDoorView.room_action(_hotspots, L10n.t("Отойти"), go_back)
	DesktopKeys.tag(_back, KEY_ESCAPE)
	if generator:
		_build_load_panel()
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


func _build_load_panel() -> void:
	_load_panel = PanelContainer.new()
	var casing := StyleBoxFlat.new()
	casing.bg_color = Color("#161d19")
	casing.border_color = Color("#7a7764")
	casing.set_border_width_all(2)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		casing.set_content_margin(side, 10)
	_load_panel.add_theme_stylebox_override("panel", casing)
	_hotspots.add_child(_load_panel)
	var rows := TerminalUI.column(_load_panel, 6)
	_load_readout = TerminalUI.label(rows, "", 19, true)
	_load_readout.add_theme_font_override("font", TerminalUI.MONO)
	_load_bar = ProgressBar.new()
	_load_bar.show_percentage = false
	_load_bar.custom_minimum_size.y = 10
	var trough := StyleBoxFlat.new()
	trough.bg_color = Color("#343b31")
	_load_bar.add_theme_stylebox_override("background", trough)
	_load_fill = StyleBoxFlat.new()
	_load_bar.add_theme_stylebox_override("fill", _load_fill)
	rows.add_child(_load_bar)
	_load_note = TerminalUI.wrapped(rows, "", 13)
	_load_note.add_theme_color_override("font_color", BEIGE)
	_load_reset = OfficeDoorView.room_action(rows, L10n.t("Сбросить нагрузку"), _reset_generator_load)
	_load_reset.set_meta("guide_target", "generator/reset")
	TerminalUI.emphasis(_load_reset, TerminalUI.AMBER)
	_load_panel.minimum_size_changed.connect(_layout, CONNECT_DEFERRED)


func _refresh_load_panel(power: NightTwo) -> void:
	var load_percent := power.generator_load() if power != null else NightTwo.NORMAL_GENERATOR_LOAD
	if generator_practice:
		load_percent = 100 if practice_load_reset else 93
	var critical := load_percent >= NightTwo.GENERATOR_RESET_THRESHOLD
	var color := Color("#ff8071") if load_percent == 100 else (Color("#ffd478") if critical else Color("#a4f7c2"))
	_load_readout.text = L10n.t("НАГРУЗКА %d%%") % load_percent
	_load_readout.add_theme_color_override("font_color", color)
	_load_bar.value = load_percent
	_load_fill.bg_color = color
	_load_reset.disabled = power == null or not power.can_reset_generator_load()
	if generator_practice:
		_load_reset.disabled = practice_load_reset
		_load_note.text = L10n.t("Сброс принят. Теперь попробуй запуск после сбоя.") if practice_load_reset else L10n.t("Учебный режим. Попробуй сброс при 93%.")
	elif power != null and power.outage:
		_load_note.text = L10n.t("Питание восстанавливается.") if power.recovery_at != -1 else L10n.t("Защита сработала. Нужен перезапуск.")
	elif power != null and power.generator_relief_remaining() > 0:
		_load_note.text = L10n.t("Нагрузка сброшена. Стабилизация: %d мин.") % power.generator_relief_remaining()
	elif critical:
		_load_note.text = L10n.t("Сброс доступен.") if not _load_reset.disabled else L10n.t("Разбери очередь заявок, чтобы снова разрешить сброс.")
	else:
		_load_note.text = L10n.t("Ручной сброс от %d%%.") % NightTwo.GENERATOR_RESET_THRESHOLD


func _reset_generator_load() -> void:
	if generator_practice:
		if not practice_load_reset:
			practice_load_reset = true
			cue.emit("relay_tick")
			_refresh()
			_action.grab_focus()
			practice_advanced.emit()
		return
	var power := night as NightTwo
	if power != null and power.reset_generator_load():
		cue.emit("relay_tick")
		_back.grab_focus()


func _reveal() -> void:
	_shade.color.a = 1.0
	var reveal := create_tween().set_trans(Tween.TRANS_SINE)
	reveal.tween_property(_shade, "color:a", 0.0, 0.31)


func _present_art(name: String) -> void:
	if _art == name:
		return
	_art = name
	var tex: Texture2D = ROOM_TEXTURES.get(name) as Texture2D
	_picture.texture = tex if tex != null else load(ROOM + name + ".jpg") as Texture2D
	_surface.set_shader_parameter("fill_cup", _in_coffee and not _local_coffee)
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
	var counter := not generator and not _in_coffee and not _in_cupboard
	var machine := night.shop.equipment_status("machine") == "installed"
	var cooler := night.shop.equipment_status("cooler") == "installed"
	_surface.set_shader_parameter("visible_stock", stock_counts(night.shop) if counter else Vector2i.ZERO)
	if is_instance_valid(_pantry) and _in_coffee and _local_coffee:
		_pantry.show_stock(_surface, night.shop, PantryView.View.BREWER, dark)
		_pantry.update_brew(_level / MACHINE_FILL)
		_pantry.set_machine_lights(_machine_lights(dark))
	elif is_instance_valid(_pantry) and not _in_coffee:
		_pantry.show_stock(_surface, night.shop, PantryView.View.CUPBOARD if _in_cupboard else PantryView.View.COUNTER, dark)
	else:
		_surface.set_shader_parameter("pantry_view", 0)
		_surface.set_shader_parameter("pantry_replace_thermos", false)
	for button in _choices:
		button.visible = counter
	_choices[0].visible = counter and not machine
	_choices[1].visible = counter and machine
	_choices[1].disabled = _busy or dark
	_choices[0].disabled = _busy or dark
	_choices[2].visible = _choices[2].visible and water > 0
	_choices[2].disabled = _busy or not _usable(0, false)
	_choices[3].visible = counter and cooler
	_choices[3].disabled = _busy or not _usable(0, true)
	_choices[4].visible = _choices[4].visible and sandwiches > 0
	_choices[4].disabled = _busy or not _usable(2, false)
	_choices[2].text = L10n.t("Выпить воду · %d") % water
	_choices[3].text = L10n.t("Вода из кулера · %d") % night.shop.local_available("water")
	_choices[1].text = L10n.t("К кофемашине · %d") % night.shop.local_available("coffee")
	_choices[4].text = L10n.t("Перекусить · %d") % sandwiches
	if is_instance_valid(_pantry):
		_refresh_cupboard(counter, machine, cooler, dark)
	DesktopKeys.caption(_back, L10n.t("Закрыть шкафчик") if _in_cupboard else (L10n.t("Отойти от кружки") if _in_coffee else (L10n.t("Подняться в каморку") if generator else L10n.t("Отойти"))))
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
	elif _in_cupboard:
		_status.text = L10n.t("Бутыли · %d     Зёрна · %d") % [night.shop.spare_refills("water"), night.shop.spare_refills("coffee")]
	elif _feedback.is_empty():
		_status.text = tr("Each supply refills its own bar: water, a sandwich or coffee.")
	if is_instance_valid(_needs):
		_needs.set_values(night.stamina)
		_needs.visible = not _in_cupboard
	_surface.set_shader_parameter("cup_level", _level)
	_surface.set_shader_parameter("cup_overflow", _in_coffee and _overflowed)
	_surface.set_shader_parameter("pour_progress", clampf(_pour_age / 0.32, 0.0, 1.0) if _in_coffee and _moving else 0.0)
	_layout()
	_visual.queue_redraw()


func _refresh_cupboard(counter: bool, machine: bool, cooler: bool, dark: bool = false) -> void:
	var account := night.shop
	_cupboard_button.visible = counter
	_cupboard_button.disabled = _busy or night.session.is_ended()
	_ready_coffee.visible = counter and machine and account.inventory.coffee > 0
	_ready_coffee.disabled = _busy or dark or not _usable(1, false)
	_reload_water.visible = _in_cupboard and cooler
	_reload_coffee.visible = _in_cupboard and machine
	_reload_water.disabled = not account.can_refill_local("water") or night.session.is_ended()
	_reload_coffee.disabled = not account.can_refill_local("coffee") or night.session.is_ended()
	_reload_water.text = L10n.t("Заменить бутыль") if account.local_loaded.water == 0 else L10n.t("В кулере · %d порц.") % account.local_loaded.water
	_reload_coffee.text = L10n.t("Засыпать зёрна") if account.local_loaded.coffee == 0 else L10n.t("В кофемашине · %d порц.") % account.local_loaded.coffee
	_reload_water.tooltip_text = L10n.t("В шкафчике нет запасных бутылей.") if account.spare_refills("water") == 0 else ""
	_reload_coffee.tooltip_text = L10n.t("В шкафчике нет зёрен.") if account.spare_refills("coffee") == 0 else ""


func _open_cupboard() -> void:
	_in_cupboard = true
	_feedback = ""
	cue.emit("latch")
	_refresh()
	_back.grab_focus()
	_reveal()


func _refill(id: String) -> void:
	if not _in_cupboard or night.session.is_ended() or not night.shop.refill_local(id):
		return
	_in_cupboard = false
	_feedback = L10n.t("Установлена новая бутыль.") if id == "water" else L10n.t("Зёрна засыпаны в кофемашину.")
	cue.emit("relay_tick")
	_refresh()
	_pantry.animate_refill(id)
	_back.grab_focus()
	_reveal()


func _refresh_starter() -> void:
	var power := night as NightTwo
	_refresh_load_panel(power)
	var needs_start := (power != null and power.outage and power.recovery_at == -1) or (generator_practice and practice_load_reset)
	_action.visible = needs_start
	if not needs_start:
		if _moving:
			_set_motion(false)
		_starter_stage = 0
		_level = 0.0
		_feedback = ""
		if generator_practice:
			_status.text = L10n.t("Сначала потренируйся сбрасывать нагрузку.")
		else:
			_status.text = L10n.t("Генератор запускается. Питание восстанавливается.") if power != null and power.recovery_at != -1 else L10n.t("Генератор в норме.")
		return
	match _starter_stage:
		0:
			_status.text = L10n.t("Отключи нагрузку перед запуском.")
			DesktopKeys.caption(_action, L10n.t("Отключить нагрузку"))
		1:
			_status.text = _feedback
			if _status.text.is_empty():
				_status.text = L10n.t("Зафиксируй обороты в отмеченной зоне.") if _moving else L10n.t("Раскрути стартер.")
			DesktopKeys.caption(_action, L10n.t("Зафиксировать обороты") if _moving else L10n.t("Запустить стартер"))
		2:
			_status.text = L10n.t("Обороты в норме. Нажми «Вернуть нагрузку», чтобы подать питание.")
			DesktopKeys.caption(_action, L10n.t("Вернуть нагрузку"))


func finish_practice() -> void:
	generator_practice = false
	practice_load_reset = false
	if _moving:
		_set_motion(false)
	_starter_stage = 0
	_refresh()


func _refresh_coffee(dark: bool) -> void:
	if _busy:
		_status.text = L10n.t("Глоток горячего кофе.")
	elif _local_coffee and dark:
		_status.text = L10n.t("Кофемашина без питания.")
	elif not _usable(1, _local_coffee):
		var stock: int = night.shop.local_available("coffee") if _local_coffee else night.shop.inventory.coffee
		_status.text = L10n.t("Кофе закончился.") if stock <= 0 else L10n.t("Ты пока не хочешь кофе.")
		if _local_coffee and stock == 0:
			if night.shop.local_used.coffee >= ShopAccount.LOCAL_PORTIONS:
				_status.text = L10n.t("Кофемашина приготовила три порции за смену.")
			elif night.shop.spare_refills("coffee") > 0:
				_status.text = L10n.t("Засыпь зёрна из шкафчика припасов.")
	elif _moving:
		if _local_coffee:
			var progress := clampf(_level / MACHINE_FILL, 0.0, 1.0)
			_status.text = L10n.t("Кофемашина варит кофе…") if progress < PantryView.POUR_START else L10n.t("Кофе готов. Наливаю в кружку…")
		else:
			_status.text = L10n.t("Останови струю, когда уровень войдёт в отмеченную зону.")
	elif _overflowed:
		_status.text = L10n.t("Кофе пролился. Вытри стол и попробуй снова.")
	elif _spilled:
		_status.text = L10n.t("Кружка слишком полная. Вылей кофе и попробуй снова.")
	elif _coffee_ready():
		_status.text = L10n.t("Кофе готов.")
	else:
		_status.text = L10n.t("Включи кофемашину.") if _local_coffee else L10n.t("Налей кофе до отметки.")
	var start := L10n.t("Сварить кофе") if _local_coffee else L10n.t("Налить кофе")
	if _spilled:
		DesktopKeys.caption(_action, L10n.t("Вытереть стол") if _overflowed else L10n.t("Вылить кофе"))
	elif _local_coffee and _moving:
		DesktopKeys.caption(_action, L10n.t("Варится…") if _level / MACHINE_FILL < PantryView.POUR_START else L10n.t("Наливает…"))
	else:
		DesktopKeys.caption(_action, L10n.t("Остановить струю") if _moving else (L10n.t("Кофе налит") if _coffee_ready() else start))
	_action.disabled = _busy or (_local_coffee and _moving) \
		or (not _moving and (_coffee_ready() or not _usable(1, _local_coffee) or (_local_coffee and dark)))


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


func _in_generator_zone() -> bool:
	return _level >= GENERATOR_LOW and _level < GENERATOR_HIGH + 1.0 / 8.0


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
					if _in_generator_zone():
						_starter_stage = 2
						cue.emit("latch")
					else:
						_feedback = L10n.t("Обороты вне отмеченной зоны. Запусти стартер ещё раз.")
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
	_level = fposmod(_level + delta * 0.52, 1.0) if generator else minf(1.0,
		_level + delta * (MACHINE_BREW_RATE if _local_coffee else COFFEE_POUR_RATE))
	if _in_coffee and _local_coffee and _level >= MACHINE_FILL:
		_level = MACHINE_FILL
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
	_feedback = [L10n.t("Глоток воды."), L10n.t("Глоток горячего кофе."), L10n.t("Быстрый перекус.")][index]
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


## True while the cupboard is open or a mug is in hand: Esc puts that away before stepping away.
func holding_something() -> bool:
	return _in_cupboard or _in_coffee


func go_back() -> void:
	if _busy:
		return
	if _in_cupboard:
		_in_cupboard = false
		_refresh()
		_cupboard_button.grab_focus()
		_reveal()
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
	if is_instance_valid(_needs):
		_needs.position = bounds.position
		_needs.size = _needs.custom_minimum_size
	if generator:
		_anchor(_action, _point(Vector2(0.68, 0.81)) - Vector2(12, 0), bounds, 1.0)
		var panel_width := minf(246.0, bounds.size.x)
		var panel_right := clampf(_point(Vector2(0.87, 0.0)).x, bounds.position.x + panel_width, bounds.end.x)
		TerminalUI.place(_load_panel, panel_right - panel_width, bounds.position.y + bounds.size.y * 0.12, panel_width, 0)
	elif _in_coffee:
		if _local_coffee:
			_anchor(_action, _point(Vector2(0.59, 0.29)), bounds)
			_anchor(_drink, _point(Vector2(0.80, 0.73)), bounds)
		else:
			_anchor(_action, _point(Vector2(0.51, 0.28)) + Vector2(28, 0), bounds)
			_anchor(_drink, _point(Vector2(0.66, 0.62)) + Vector2(12, 15), bounds)
	elif _in_cupboard:
		_anchor(_reload_water, _point(Vector2(0.37, 0.84)), bounds, 0.5)
		_anchor(_reload_coffee, _point(Vector2(0.67, 0.84)), bounds, 0.5)
	else:
		_anchor(_choices[0], _point(Vector2(0.30, 0.55)) - Vector2(16, 0), bounds, 1.0)
		# Captions sit beside the props on the empty wall and worktop, never over a model.
		_anchor(_choices[1], _point(Vector2(0.228, 0.43)), bounds, 1.0)
		_anchor(_choices[2], _point(Vector2(0.555, 0.47)), bounds, 0.5)
		_anchor(_choices[3], _point(Vector2(0.737, 0.50)), bounds)
		_anchor(_choices[4], _point(Vector2(0.84, 0.70)), bounds, 0.5)
		_anchor(_cupboard_button, _point(Vector2(0.51, 0.92)), bounds, 0.5)
		_anchor(_ready_coffee, _point(Vector2(0.228, 0.51)), bounds, 1.0)
	var caption_right := _back.position.x - 14.0
	if is_instance_valid(_cupboard_button) and _cupboard_button.visible:
		caption_right = minf(caption_right, _cupboard_button.position.x - 14.0)
	var caption_width := maxf(200.0, caption_right - bounds.position.x)
	TerminalUI.place(_status, bounds.position.x, bounds.end.y - 52.0, caption_width, 52.0)
	_visual.queue_redraw()


func _anchor(button: Button, point: Vector2, bounds: Rect2, align: float = 0.0) -> void:
	var minimum := button.get_combined_minimum_size()
	button.size = minimum
	button.position = (point - minimum * Vector2(align, 0.5)).clamp(bounds.position, bounds.end - minimum)


func _point(uv: Vector2) -> Vector2:
	var output_aspect := size.x / maxf(size.y, 1.0)
	var ratio := Vector2(output_aspect / 1.6, 1.6 / output_aspect)
	var framing := ratio.max(Vector2.ONE) if _in_cupboard or (_in_coffee and _local_coffee) else ratio.min(Vector2.ONE)
	return ((uv - Vector2(0.5, 0.5)) / framing + Vector2(0.5, 0.5)) * size


func _draw_instruments() -> void:
	if generator:
		if _starter_stage == 0:
			return
		for index in range(9):
			var fraction := index / 8.0
			var mark := _point(Vector2(0.642 + index * 0.0187, 0.659))
			var target := fraction >= GENERATOR_LOW and fraction <= GENERATOR_HIGH
			var active := fraction <= _level
			var ink := Color("#b9ffd1") if target else Color("#ffba72")
			var diode := Rect2(mark - Vector2(4, 10), Vector2(8, 20))
			if active:
				_visual.draw_rect(diode.grow(2.0), Color(ink, 0.23))
				_visual.draw_rect(diode, ink)
			else:
				_visual.draw_rect(diode, Color(ink, 0.35) if target else Color("#302b24"))
				if target:
					_visual.draw_rect(diode, Color(ink, 0.82), false, 1.0)
	elif _in_coffee and not _local_coffee and not _busy:
		var top := _point(Vector2(0.389, 0.525))
		var bottom := _point(Vector2(0.389, 0.775))
		_visual.draw_line(top, bottom, Color("#34302b"), 5, true)
		_visual.draw_line(bottom.lerp(top, COFFEE_LOW), bottom.lerp(top, COFFEE_HIGH), Color("#a5b994"), 5, true)
		if _level > 0.0:
			var pointer := bottom.lerp(top, _level)
			_visual.draw_line(pointer - Vector2(7, 0), pointer + Vector2(7, 0), Color("#e4c8a0"), 2, true)



## Power, heating and pour lights on the machine's panel follow the brewing stages.
func _machine_lights(dark: bool) -> Array:
	if dark:
		return [0.0, 0.0, 0.0]
	var progress := clampf(_level / MACHINE_FILL, 0.0, 1.0)
	var blink := 0.55 + 0.45 * sin(_pour_age * TAU * 1.6)
	if _moving:
		# Amber blinks while brewing; green comes on only once the coffee is ready to pour.
		return [1.0, blink, 0.0] if progress < PantryView.POUR_START else [1.0, 0.0, 1.0]
	if _coffee_ready():
		return [1.0, 0.0, 1.0]
	return [0.0, 0.0, 0.0]
