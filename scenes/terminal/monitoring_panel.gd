class_name MonitoringPanel
extends MarginContainer
## "Мониторинг": a 1999 SCADA-style board for the building's power and supplies. It reads the
## night, the shop and the doors directly and polls twice a second, so it never owns any state.
## Cameras stay in their own application; the operator's needs stay in the taskbar tray.
## Calm board on purpose: a card shows its explanation, the load lamps, the trend and the reserve
## wiring only when they matter; in the normal state the long explanations live in tooltips.

signal room_requested(destination: String)
signal app_requested(app: String)
signal camera_requested(index: int)
signal load_reset

enum Level { OK, WARNING, ALARM }

const BOARD := Color("#0b1411")
const BEZEL := Color("#3b5a4c")
const DARK_LAMP := Color("#22332c")
const DIM := Color("#6f8577")
const LED := Color("#9fe6a6")
const WARN_LOAD := 75
const TREND_MINUTES := 30
const DOOR_NAMES := ["Outer door · street entrance", "Dispatch room door"]
const DOOR_STATES := {
	SurveillanceSystem.Door.LOCKED: ["LOCKED", LED],
	SurveillanceSystem.Door.CLOSED: ["CLOSED", TerminalUI.AMBER],
	SurveillanceSystem.Door.OPEN: ["OPEN", TerminalUI.RED],
}
const RESERVE_TARGETS := ["cameras", "doors", "terminal"]
const RESERVE_CAPTIONS := {"cameras": "CAMERAS", "doors": "DOORS", "terminal": "TERMINAL"}
const SUPPLIES := {
	"coffee": {"title": "Coffee machine", "stock": "Bean stock: %d serv. (%s)", "unit": ["%d pack", "%d packs"]},
	"water": {"title": "Water cooler", "stock": "Water stock: %d serv. (%s)", "unit": ["%d bottle", "%d bottles"]},
}

var night: NightOne
var shop: ShopAccount
var surveillance: SurveillanceSystem
var session: DispatchSession
## Generator load samples, one per game minute, owned by the desktop so they survive closing the app.
var history: Array[int] = []

var _blink := true
var _grid: GridContainer
var _clock: Label
var _overall_lamp: Lamp
var _overall: Label
var _dial: Dial
var _readout: Label
var _load_lamps: Array[Lamp] = []
var _trend: Trend
var _generator_state: Label
var _generator_note: Label
var _generator_lamp: Lamp
var _reset_button: Button
var _go_button: Button
var _reserve_lamp: Lamp
var _reserve_lamps: Dictionary[String, Lamp] = {}
var _reserve_state: Label
var _reserve_note: Label
var _shop_button: Button
var _locks_lamp: Lamp
var _door_lamps: Array[Lamp] = []
var _door_states: Array[Label] = []
var _door_heat: Array[Segments] = []
var _door_heat_text: Array[Label] = []
var _door_notes: Array[Label] = []
var _door_tags: Array[Label] = []
var _line_heat: Label
var _supplies_lamp: Lamp
var _supply_pips: Dictionary[String, Pips] = {}
var _supply_state: Dictionary[String, Label] = {}
var _supply_notes: Dictionary[String, Label] = {}
var _load_lamp_row: Control
var _reserve_wiring: Array[Control] = []
var _line_row: Control
var _generator_cell: Control
var _reserve_cell: Control
var _locks_cell: Control
var _supplies_cell: Control


func _ready() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(scroll)
	var body := TerminalUI.column(scroll, 8)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_build_header(body)
	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(_grid)
	_build_generator()
	_build_reserve()
	_build_locks()
	_build_supplies()
	resized.connect(_fit_columns)
	var timer := Timer.new()
	timer.wait_time = 0.5
	timer.autostart = true
	add_child(timer)
	timer.timeout.connect(_tick)
	_refresh()
	_dial.snap()


# --- Shared assessment, also used by the taskbar tray --------------------------------------

static func power_of(source: NightOne) -> NightTwo:
	return source as NightTwo


static func generator_load_of(source: NightOne) -> int:
	var power := power_of(source)
	return power.generator_load() if power != null else NightTwo.NORMAL_GENERATOR_LOAD


## The most urgent problem on the board: {"level": Level, "lines": Array[String]}.
static func assess(source: NightOne) -> Dictionary:
	var power := power_of(source)
	var lines: Array[String] = []
	var level: int = Level.OK
	if power == null or power.session.is_ended():
		return {"level": level, "lines": [TranslationServer.translate("All systems normal.")]}
	var load := power.generator_load()
	if power.outage:
		level = Level.ALARM
		lines.append(TranslationServer.translate("Main generator stopped."))
	elif power.overload_remaining() >= 0:
		level = Level.ALARM
		lines.append(TranslationServer.translate("Line overload · shutdown in %d min.") % power.overload_remaining())
	elif load >= NightTwo.GENERATOR_RESET_THRESHOLD:
		level = Level.ALARM
		lines.append(TranslationServer.translate("Generator %d%% · reset needed in Monitoring.") % load)
	elif load >= WARN_LOAD:
		level = Level.WARNING
		lines.append(TranslationServer.translate("Generator %d%% · load rising.") % load)
	for index in range(2):
		var door := TranslationServer.translate("Entrance") if index == 0 else TranslationServer.translate("Dispatch room")
		if power.is_lock_cooling(index):
			level = Level.ALARM
			lines.append(TranslationServer.translate("%s · lock protection tripped, cooling %d min.") % [door, power.lock_cooldown_remaining(index)])
		elif power.is_lock_hot(index):
			level = maxi(level, Level.WARNING)
			lines.append(TranslationServer.translate("%s · lock overheating.") % door)
	if lines.is_empty():
		lines.append(TranslationServer.translate("All systems normal."))
	return {"level": level, "lines": lines}


static func level_color(level: int) -> Color:
	match level:
		Level.ALARM:
			return TerminalUI.RED
		Level.WARNING:
			return TerminalUI.AMBER
	return LED


# --- Layout -------------------------------------------------------------------------------

func _fit_columns() -> void:
	_grid.columns = 1 if size.x < 700.0 else 2


func _build_header(parent: Node) -> void:
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", _plate(Color("#13211c"), 6, 4))
	parent.add_child(bar)
	var row := TerminalUI.row(bar, 8)
	_overall_lamp = _lamp(row, 16)
	var title := _mono(row, tr("POWER CONTROL BOARD · 911 DISPATCH"), 14, TerminalUI.AMBER)
	title.add_theme_font_override("font", TerminalUI.BOLD)
	_overall = _mono(row, "", 13, LED)
	_overall.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_overall.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_clock = _mono(row, "", 13, DIM)


func _cell(title: String) -> Array:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", _plate(BOARD, 9, 8))
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_grid.add_child(frame)
	var column := TerminalUI.column(frame, 6)
	var head := TerminalUI.row(column, 6)
	var lamp := _lamp(head, 12)
	var caption := _mono(head, title, 14, TerminalUI.INK)
	caption.add_theme_font_override("font", TerminalUI.BOLD)
	var rule := ColorRect.new()
	rule.color = BEZEL
	rule.custom_minimum_size.y = 1
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(rule)
	frame.mouse_filter = Control.MOUSE_FILTER_PASS
	return [column, lamp, frame]


func _build_generator() -> void:
	var cell := _cell(tr("MAIN GENERATOR"))
	var column: VBoxContainer = cell[0]
	_generator_lamp = cell[1]
	_generator_cell = cell[2]
	var top := TerminalUI.row(column, 10)
	_dial = Dial.new()
	_dial.custom_minimum_size = Vector2(150, 92)
	top.add_child(_dial)
	var side := TerminalUI.column(top, 4)
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var readings := TerminalUI.row(side, 12)
	_readout = _mono(readings, "", 28, LED)
	_readout.add_theme_font_override("font", TerminalUI.BOLD)
	_readout.custom_minimum_size.x = 78
	var lamps := TerminalUI.row(readings, 8)
	lamps.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_load_lamp_row = lamps
	for caption: String in [tr("NORMAL"), tr("HIGH"), tr("RESET"), tr("FAULT")]:
		var holder := TerminalUI.column(lamps, 2)
		var lamp := _lamp(holder, 13)
		lamp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var text := _mono(holder, caption, 10, DIM)
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_load_lamps.append(lamp)
	_generator_state = _mono(side, "", 13, TerminalUI.INK)
	_generator_state.add_theme_font_override("font", TerminalUI.BOLD)
	_generator_state.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_trend = Trend.new()
	_trend.custom_minimum_size = Vector2(0, 36)
	_trend.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_trend.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(_trend)
	var bottom := TerminalUI.row(column, 8)
	bottom.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_generator_note = TerminalUI.wrapped(bottom, "", 13)
	_generator_note.add_theme_color_override("font_color", TerminalUI.SOFT)
	_generator_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_reset_button = TerminalUI.button(bottom, L10n.t("Сбросить нагрузку"), _on_reset_load, "", "", 30)
	_reset_button.size_flags_vertical = Control.SIZE_SHRINK_END
	_go_button = TerminalUI.button(bottom, tr("To generator"), room_requested.emit.bind("generator"), "", "", 30)
	_go_button.tooltip_text = tr("Get up from the desk and go down to the generator")
	_go_button.size_flags_vertical = Control.SIZE_SHRINK_END
	TerminalUI.emphasis(_go_button, TerminalUI.RED)


func _build_reserve() -> void:
	var cell := _cell(tr("BACKUP GENERATOR"))
	var column: VBoxContainer = cell[0]
	_reserve_lamp = cell[1]
	_reserve_cell = cell[2]
	_reserve_wiring.append(_mono(column, tr("CONNECTED SYSTEM"), 12, DIM))
	var lamps := TerminalUI.row(column, 18)
	_reserve_wiring.append(lamps)
	for id: String in RESERVE_TARGETS:
		var holder := TerminalUI.row(lamps, 6)
		_reserve_lamps[id] = _lamp(holder, 14)
		_mono(holder, tr(RESERVE_CAPTIONS[id]), 13, TerminalUI.INK)
	_reserve_state = _mono(column, "", 18, TerminalUI.INK)
	_reserve_state.add_theme_font_override("font", TerminalUI.BOLD)
	_reserve_note = TerminalUI.wrapped(column, "", 13)
	_reserve_note.add_theme_color_override("font_color", TerminalUI.SOFT)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(spacer)
	_shop_button = TerminalUI.button(column, tr("Open shop"), app_requested.emit.bind("Shop"), "", "shop", 30)
	_shop_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN


func _build_locks() -> void:
	var cell := _cell(tr("ELECTRIC LOCKS"))
	var column: VBoxContainer = cell[0]
	_locks_lamp = cell[1]
	_locks_cell = cell[2]
	var line_row := TerminalUI.row(column, 6)
	_line_row = line_row
	_mono(line_row, tr("LINE HEAT"), 11, DIM)
	_line_heat = _mono(line_row, "", 12, TerminalUI.INK)
	_line_heat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_line_heat.tooltip_text = tr("An old wiring fault: the switchboard, locks and generator share one line. Cases without crews heat the locks twice as fast.")
	_line_heat.mouse_filter = Control.MOUSE_FILTER_PASS
	for index in range(2):
		if index > 0:
			var gap := Control.new()
			gap.custom_minimum_size.y = 4
			column.add_child(gap)
		var head := TerminalUI.row(column, 6)
		var name_label := TerminalUI.label(head, tr(DOOR_NAMES[index]), 14, true)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_door_tags.append(_mono(head, "", 11, TerminalUI.BLUE))
		var camera := TerminalUI.button(head, tr("Cam %02d") % (index + 1), camera_requested.emit.bind(index), "", "camera", 24)
		camera.tooltip_text = tr("Open camera %02d") % (index + 1)
		var state := TerminalUI.row(column, 8)
		_door_lamps.append(_lamp(state, 13))
		var state_text := _mono(state, "", 13, TerminalUI.INK)
		state_text.custom_minimum_size.x = 76
		_door_states.append(state_text)
		_mono(state, tr("HEAT"), 11, DIM)
		var heat := Segments.new()
		heat.custom_minimum_size = Vector2(90, 14)
		heat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		heat.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		state.add_child(heat)
		_door_heat.append(heat)
		var heat_text := _mono(state, "", 12, TerminalUI.INK)
		heat_text.custom_minimum_size.x = 40
		heat_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_door_heat_text.append(heat_text)
		var note := TerminalUI.wrapped(column, "", 13)
		note.add_theme_color_override("font_color", TerminalUI.SOFT)
		_door_notes.append(note)


func _build_supplies() -> void:
	var cell := _cell(tr("COFFEE MACHINE & COOLER"))
	var column: VBoxContainer = cell[0]
	_supplies_lamp = cell[1]
	_supplies_cell = cell[2]
	for id: String in SUPPLIES:
		var head := TerminalUI.row(column, 8)
		var name_label := TerminalUI.label(head, tr(SUPPLIES[id].title), 14, true)
		name_label.custom_minimum_size.x = 104
		var pips := Pips.new()
		pips.kind = id
		pips.custom_minimum_size = Vector2(3 * 22 + 2 * 4, 22)
		head.add_child(pips)
		_supply_pips[id] = pips
		var state := _mono(head, "", 12, TerminalUI.INK)
		state.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		state.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_supply_state[id] = state
		var note := TerminalUI.wrapped(column, "", 13)
		note.add_theme_color_override("font_color", TerminalUI.SOFT)
		_supply_notes[id] = note
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(spacer)
	var buttons := TerminalUI.row(column, 6)
	TerminalUI.button(buttons, tr("To supplies"), room_requested.emit.bind("break_room"), "", "", 30)
	TerminalUI.button(buttons, tr("Shop"), app_requested.emit.bind("Shop"), "", "shop", 30)


# --- Refresh ------------------------------------------------------------------------------

func _tick() -> void:
	_blink = not _blink
	_refresh()


func _refresh() -> void:
	if session == null:
		return
	var verdict := assess(night)
	var level: int = verdict.level
	_set_lamp(_overall_lamp, level_color(level), level == Level.ALARM)
	_overall.text = "  ".join(verdict.lines)
	_overall.add_theme_color_override("font_color", level_color(level))
	_clock.text = tr("POLL %s") % session.time_label()
	_refresh_generator()
	_refresh_reserve()
	_refresh_locks()
	_refresh_supplies()


func _refresh_generator() -> void:
	var power := power_of(night)
	var load := generator_load_of(night)
	var outage := power != null and power.outage
	var color := TerminalUI.RED if outage or load >= NightTwo.GENERATOR_RESET_THRESHOLD \
		else (TerminalUI.AMBER if load >= WARN_LOAD else LED)
	_dial.target = 0.0 if outage else float(load)
	_dial.dead = outage
	_readout.text = "---%" if outage else "%d%%" % load
	_readout.add_theme_color_override("font_color", color)
	var lit := [not outage and load < WARN_LOAD, not outage and load >= WARN_LOAD and load < NightTwo.GENERATOR_RESET_THRESHOLD,
		not outage and load >= NightTwo.GENERATOR_RESET_THRESHOLD, outage]
	var colors := [LED, TerminalUI.AMBER, TerminalUI.RED, TerminalUI.RED]
	for index in range(_load_lamps.size()):
		_set_lamp(_load_lamps[index], colors[index] if lit[index] else DARK_LAMP, lit[index] and index >= 2)
	_set_lamp(_generator_lamp, color, outage or load >= NightTwo.GENERATOR_RESET_THRESHOLD)
	var samples: Array[int] = history.duplicate()
	if samples.is_empty() or samples.back() != (100 if outage else load):
		samples.append(100 if outage else load)
	_trend.samples = samples.slice(-TREND_MINUTES)
	_trend.queue_redraw()
	var state := tr("RUNNING · NORMAL")
	var note := tr("Old wiring: the generator shares a line with the switchboard, and the call queue loads it. Load reset is available here from %d%%.") % NightTwo.GENERATOR_RESET_THRESHOLD
	if power == null:
		pass
	elif outage:
		var cause: String = {"generator": tr("lost stability"), "queue": tr("cases overloaded the line"),
			"lock": tr("electric lock protection tripped"), "basement_intruder": tr("damaged in basement")}.get(str(power.scene_events.get("outage_cause", "")), tr("shut down"))
		state = tr("STOPPED · %s") % cause
		if power.recovery_at != -1:
			note = tr("Starting up. Power returns in %d min.") % maxi(0, power.recovery_at - session.minute)
		else:
			note = tr("Start the generator manually downstairs.")
			if power.fallback_at != -1:
				note += tr(" Auto-start in %d min.") % maxi(0, power.fallback_at - session.minute)
	elif power.overload_remaining() >= 0:
		state = tr("LINE OVERLOAD")
		note = tr("Two cases are waiting for crews. Assign crews or shed the load here. Shutdown in %d min.") \
			% power.overload_remaining()
	elif power.generator_relief_remaining() > 0:
		state = tr("RELIEF AFTER RESET")
		note = tr("Load shed. The generator stays stable for %d more min.") % power.generator_relief_remaining()
	elif load >= NightTwo.GENERATOR_RESET_THRESHOLD:
		state = tr("RESET NEEDED")
		note = tr("The generator is losing stability. Shed the load here before it shuts down.")
	elif load >= WARN_LOAD:
		state = tr("HIGH LOAD")
		note = tr("Load is approaching %d%%. A reset will become available here.") % NightTwo.GENERATOR_RESET_THRESHOLD
	_generator_state.text = state
	_generator_state.add_theme_color_override("font_color", color if power != null else LED)
	var can_reset := power != null and power.can_reset_generator_load()
	_reset_button.visible = not outage
	_reset_button.disabled = not can_reset
	_reset_button.tooltip_text = L10n.t("Сброс доступен.") if can_reset else (L10n.t("Ручной сброс от %d%%.") % NightTwo.GENERATOR_RESET_THRESHOLD)
	TerminalUI.emphasis(_reset_button, TerminalUI.RED if (can_reset and power.overload_remaining() >= 0) else (TerminalUI.AMBER if can_reset else TerminalUI.INK))
	_go_button.visible = outage
	var calm := power == null or (not outage and load < WARN_LOAD and power.overload_remaining() < 0 \
		and power.generator_relief_remaining() <= 0)
	_load_lamp_row.visible = not calm
	_trend.visible = not calm
	_quiet_note(_generator_note, _generator_cell, note, calm)


func _on_reset_load() -> void:
	var power := power_of(night)
	if power != null and power.reset_generator_load():
		load_reset.emit()
		_refresh()


func _refresh_reserve() -> void:
	var power := power_of(night)
	var purchase := shop.equipment_purchase("generator") if shop != null else {}
	var status := str(purchase.get("status", ""))
	var target := str(purchase.get("target", ""))
	var outage := power != null and power.outage
	var installed := status == "installed"
	for id: String in RESERVE_TARGETS:
		var lit := installed and id == target
		_set_lamp(_reserve_lamps[id], (LED if outage else TerminalUI.AMBER) if lit else DARK_LAMP, lit and outage and _blink)
	var system_name := str(ShopAccount.PRODUCTS.generator.targets.get(target, ""))
	_shop_button.visible = status.is_empty()
	for control in _reserve_wiring:
		control.visible = not status.is_empty()
	_quiet_note(_reserve_note, _reserve_cell, "", false)
	if status.is_empty():
		_reserve_state.text = tr("NOT INSTALLED")
		_reserve_state.add_theme_color_override("font_color", DIM)
		_quiet_note(_reserve_note, _reserve_cell, tr("In a blackout everything loses power. The main generator takes longer to start. A backup can be bought in the shop, Equipment section."), true)
		_set_lamp(_reserve_lamp, DARK_LAMP)
	elif not installed:
		_reserve_state.text = tr("AWAITING INSTALL")
		_reserve_state.add_theme_color_override("font_color", TerminalUI.AMBER)
		_reserve_note.text = tr("Installers will connect it between shifts. System: %s.") % system_name
		_set_lamp(_reserve_lamp, TerminalUI.AMBER)
	elif outage:
		_reserve_state.text = tr("POWERING · ") + system_name.to_upper()
		_reserve_state.add_theme_color_override("font_color", LED)
		_reserve_note.text = tr("The main generator is down. The backup powers only this system; everything else is dark.")
		_set_lamp(_reserve_lamp, LED, true)
	else:
		_reserve_state.text = tr("STANDBY")
		_reserve_state.add_theme_color_override("font_color", TerminalUI.AMBER)
		_reserve_note.text = tr("Switches on by itself in a blackout and will power: %s. Restarting the main generator will take less time.") % system_name
		_set_lamp(_reserve_lamp, LED)
	if not status.is_empty():
		_reserve_note.visible = true


func _refresh_locks() -> void:
	var power := power_of(night)
	var worst: int = Level.OK
	var queue := power.line_waiting if power != null else 0
	_line_heat.text = (tr("×2 · %d cases without crews") % queue) if queue >= 2 else (tr("×1 · normal") if queue == 0 else tr("×1 · 1 case without a crew"))
	_line_heat.add_theme_color_override("font_color", TerminalUI.AMBER if queue >= 2 else TerminalUI.INK)
	_line_row.visible = queue > 0
	var calm_tips: Array[String] = []
	for index in range(2):
		var door := surveillance.door_state(index) if surveillance != null else SurveillanceSystem.Door.CLOSED
		var shown: Array = DOOR_STATES[door]
		_door_states[index].text = tr(shown[0])
		_door_states[index].add_theme_color_override("font_color", shown[1])
		var heat := power.lock_heat_ratio(index) if power != null else 0.0
		var cooling := power != null and power.is_lock_cooling(index)
		var hot := power != null and power.is_lock_hot(index)
		_door_heat[index].ratio = 1.0 if cooling else heat
		_door_heat[index].warning = power.lock_warning_ratio(index) if power != null else 0.6
		_door_heat[index].alarm = cooling
		_door_heat[index].blink = _blink
		_door_heat[index].queue_redraw()
		_door_heat_text[index].text = "%d%%" % roundi(100.0 * (1.0 if cooling else heat))
		_door_tags[index].text = tr("REINFORCED") if power != null and power.reinforced_lock(index) else ""
		var lamp_color: Color = shown[1]
		var note := tr("Normal. A locked lock heats up. Because of the old wiring, cases without crews heat it twice as fast.") \
			if power == null or power.locks_overheat() else tr("Normal.")
		if cooling:
			lamp_color = TerminalUI.RED
			note = tr("Protection tripped. The door is closed but not locked. Cooling for %d more min.") % power.lock_cooldown_remaining(index)
			worst = Level.ALARM
		elif hot:
			lamp_color = TerminalUI.RED
			note = power.lock_load_hint(index)
			worst = maxi(worst, Level.WARNING)
		elif surveillance != null and surveillance.doors_without_power:
			note = tr("No power. Remote control unavailable.")
			lamp_color = DIM
		elif surveillance != null and surveillance.emergency_doors:
			note = tr("Lock on backup power.")
		elif door == SurveillanceSystem.Door.OPEN:
			note = tr("Door open.")
		_set_lamp(_door_lamps[index], lamp_color, cooling or hot)
		var calm := not cooling and not hot and door != SurveillanceSystem.Door.OPEN \
			and not (surveillance != null and (surveillance.doors_without_power or surveillance.emergency_doors))
		_door_notes[index].text = note
		_door_notes[index].visible = not calm
		if calm and calm_tips.is_empty():
			calm_tips.append(note)
	_locks_cell.tooltip_text = "\n".join(calm_tips)
	_set_lamp(_locks_lamp, level_color(worst), worst == Level.ALARM)


func _refresh_supplies() -> void:
	var worst: int = Level.OK
	var any_installed := false
	for id: String in SUPPLIES:
		var info: Dictionary = SUPPLIES[id]
		var machine: String = ShopAccount.LOCAL_SUPPLIES[id][0]
		var stock_id: String = ShopAccount.LOCAL_SUPPLIES[id][1]
		var status := shop.equipment_status(machine) if shop != null else ""
		var pips: Pips = _supply_pips[id]
		var state: Label = _supply_state[id]
		var note: Label = _supply_notes[id]
		if status != "installed":
			pips.loaded = 0
			pips.installed = false
			pips.queue_redraw()
			state.text = tr("NOT INSTALLED") if status.is_empty() else tr("AWAITING INSTALL")
			state.add_theme_color_override("font_color", DIM if status.is_empty() else TerminalUI.AMBER)
			note.text = tr("Available in the shop, Equipment section.") if status.is_empty() else tr("Will be installed between shifts.")
			# "Not installed" already says it all; the shop hint stays on hover.
			note.visible = not status.is_empty()
			state.tooltip_text = note.text
			state.mouse_filter = Control.MOUSE_FILTER_PASS
			continue
		note.visible = true
		any_installed = true
		var available := shop.local_available(id)
		var loaded := int(shop.local_loaded[id])
		var spare := int(shop.inventory[stock_id])
		pips.installed = true
		pips.loaded = available
		pips.queue_redraw()
		var incoming := _incoming_refills(stock_id)
		var refills := shop.spare_refills(id)
		var stock_text := tr(info.stock) % [spare, tr_n(info.unit[0], info.unit[1], refills) % refills]
		if incoming > 0:
			stock_text += tr(" · %s more on the way") % (tr_n(info.unit[0], info.unit[1], incoming) % incoming)
		if available > 0:
			state.text = tr("READY · %d/%d") % [available, ShopAccount.LOCAL_PORTIONS]
			state.add_theme_color_override("font_color", LED)
		elif loaded == 0 and spare > 0:
			state.text = tr("EMPTY · REFILL")
			state.add_theme_color_override("font_color", TerminalUI.AMBER)
			stock_text += tr(". Refill from the cabinet by the counter.")
			worst = maxi(worst, Level.WARNING)
		elif loaded > 0:
			state.text = tr("SHIFT LIMIT")
			state.add_theme_color_override("font_color", TerminalUI.AMBER)
			stock_text += tr(". No more than %d servings per shift.") % ShopAccount.LOCAL_PORTIONS
		else:
			state.text = tr("EMPTY · NO STOCK")
			state.add_theme_color_override("font_color", TerminalUI.RED)
			stock_text += tr(". Order more in the shop.")
			worst = Level.ALARM
		note.text = stock_text
	_set_lamp(_supplies_lamp, level_color(worst) if any_installed else DARK_LAMP)


## Long explanations are for when something needs doing; in the calm state they move to the
## card's tooltip so the board shows only the readings.
func _quiet_note(note: Label, cell: Control, text: String, calm: bool) -> void:
	note.text = text
	note.visible = not calm and not text.is_empty()
	cell.tooltip_text = text if calm else ""


func _incoming_refills(stock_id: String) -> int:
	var count := 0
	for order: Dictionary in shop.orders:
		if order.group == "refills" and order.status == "waiting":
			for line: Dictionary in order.lines:
				if line.id == stock_id:
					count += int(line.quantity)
	return count


# --- Widgets ------------------------------------------------------------------------------

func _mono(parent: Node, text: String, font_size: int, color: Color) -> Label:
	var result := TerminalUI.label(parent, text, font_size)
	result.add_theme_font_override("font", TerminalUI.MONO)
	result.add_theme_color_override("font_color", color)
	return result


func _lamp(parent: Node, edge: int) -> Lamp:
	var lamp := Lamp.new()
	lamp.custom_minimum_size = Vector2(edge, edge)
	lamp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(lamp)
	return lamp


func _set_lamp(lamp: Lamp, color: Color, blinking: bool = false) -> void:
	var shown := color if not blinking or _blink else color.darkened(0.6)
	if lamp.color != shown:
		lamp.color = shown
		lamp.queue_redraw()


static func _plate(color: Color, inset_x: int, inset_y: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = BEZEL
	style.set_border_width_all(1)
	style.set_corner_radius_all(2)
	style.content_margin_left = inset_x
	style.content_margin_right = inset_x
	style.content_margin_top = inset_y
	style.content_margin_bottom = inset_y
	return style


## A round indicator lamp with a soft halo when lit.
class Lamp extends Control:
	var color := MonitoringPanel.DARK_LAMP

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var center := size * 0.5
		var radius := minf(size.x, size.y) * 0.5
		var lit := color != MonitoringPanel.DARK_LAMP
		if lit:
			draw_circle(center, radius, Color(color, 0.25))
		draw_circle(center, radius - 1.0, Color("#0a100d"))
		draw_circle(center, radius - 2.0, color)
		if lit:
			draw_circle(center - Vector2(radius, radius) * 0.28, maxf(1.0, radius * 0.28), Color(1, 1, 1, 0.55))


## Analog load meter: green to 75%, amber to 90%, red above, with a lazy needle.
class Dial extends Control:
	var target := 38.0
	var dead := false
	var _value := 0.0
	var _shown := 0.0
	var _time := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func snap() -> void:
		_value = target
		queue_redraw()

	func _process(delta: float) -> void:
		_time += delta
		var wobble := 0.0 if dead else sin(_time * 7.3) * 0.35 + sin(_time * 2.1) * 0.25
		_value = move_toward(_value, target, delta * 40.0)
		_shown = clampf(_value + wobble, 0.0, 100.0)
		queue_redraw()

	func _angle(value: float) -> float:
		return lerpf(PI * 1.1, PI * 1.9, value / 100.0)

	func _draw() -> void:
		var center := Vector2(size.x * 0.5, size.y - 14.0)
		var radius := minf(size.x * 0.5 - 10.0, size.y - 22.0)
		draw_rect(Rect2(Vector2.ZERO, size), Color("#0e1a15"))
		draw_rect(Rect2(Vector2.ZERO, size), MonitoringPanel.BEZEL, false, 1.0)
		var bands := [[0.0, 75.0, Color("#3f7a4a")], [75.0, 90.0, Color("#9a7a3c")], [90.0, 100.0, Color("#a2463f")]]
		for band: Array in bands:
			draw_arc(center, radius, _angle(band[0]), _angle(band[1]), 24, band[2], 5.0, true)
		var font := TerminalUI.MONO
		for step in range(11):
			var angle := _angle(step * 10.0)
			var direction := Vector2.from_angle(angle)
			var inner := radius - (9.0 if step % 5 == 0 else 5.0)
			draw_line(center + direction * (radius + 3.0), center + direction * inner, Color("#c7d4c3"), 1.0, true)
			if step % 5 == 0:
				var text := str(step * 10)
				var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
				draw_string(font, center + direction * (radius - 17.0) + Vector2(-width * 0.5, 4.0), text,
					HORIZONTAL_ALIGNMENT_LEFT, -1, 10, MonitoringPanel.DIM)
		var needle := Vector2.from_angle(_angle(_shown))
		var tint := TerminalUI.RED if _shown >= 90.0 else TerminalUI.AMBER
		draw_line(center, center + needle * (radius - 4.0), tint, 2.0, true)
		draw_circle(center, 5.0, Color("#55695d"))
		draw_circle(center, 2.5, tint)
		draw_string(font, Vector2(6, size.y - 4), "%", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, MonitoringPanel.DIM)
		if dead:
			draw_string(font, Vector2(size.x - 34, size.y - 4), tr("STOP"), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, TerminalUI.RED)


## Strip chart of the generator load over the last half hour of game time.
class Trend extends Control:
	var samples: Array[int] = []

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var area := Rect2(Vector2.ZERO, size)
		draw_rect(area, Color("#0e1a15"))
		for fraction: float in [0.25, 0.5, 0.75]:
			var y := size.y * fraction
			draw_line(Vector2(0, y), Vector2(size.x, y), Color("#1b2b24"), 1.0)
		var limit_y := size.y * (1.0 - NightTwo.GENERATOR_RESET_THRESHOLD / 100.0)
		var x := 0.0
		while x < size.x:
			draw_line(Vector2(x, limit_y), Vector2(minf(size.x, x + 4.0), limit_y), Color("#a2463f"), 1.0)
			x += 8.0
		draw_rect(area, MonitoringPanel.BEZEL, false, 1.0)
		draw_string(TerminalUI.MONO, Vector2(4, 11), tr("TREND %d MIN") % MonitoringPanel.TREND_MINUTES,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 9, MonitoringPanel.DIM)
		if samples.is_empty():
			return
		var points := PackedVector2Array()
		var step := size.x / float(MonitoringPanel.TREND_MINUTES - 1)
		var start := size.x - step * (samples.size() - 1)
		for index in range(samples.size()):
			points.append(Vector2(start + step * index, size.y - 2.0 - (size.y - 4.0) * samples[index] / 100.0))
		var last := samples.back() as int
		var tint := TerminalUI.RED if last >= NightTwo.GENERATOR_RESET_THRESHOLD else (TerminalUI.AMBER if last >= MonitoringPanel.WARN_LOAD else MonitoringPanel.LED)
		if points.size() == 1:
			points.insert(0, Vector2(maxf(0.0, points[0].x - step), points[0].y))
		draw_polyline(points, tint, 1.5, true)
		draw_circle(points[points.size() - 1], 2.5, tint)


## Lock heat as a row of LED segments with a mark where the warning starts.
class Segments extends Control:
	const COUNT := 16
	var ratio := 0.0
	var warning := 0.6
	var alarm := false
	var blink := true

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#0e1a15"))
		var gap := 2.0
		var width := (size.x - 2.0 - gap * (COUNT - 1)) / COUNT
		var lit := ceili(ratio * COUNT - 0.001)
		for index in range(COUNT):
			var share := (index + 0.5) / COUNT
			var color := MonitoringPanel.LED if share < warning else (TerminalUI.AMBER if share < 0.92 else TerminalUI.RED)
			if alarm:
				color = TerminalUI.RED if blink else Color("#5a2724")
			if index >= lit:
				color = MonitoringPanel.DARK_LAMP
			draw_rect(Rect2(1.0 + index * (width + gap), 2.0, width, size.y - 4.0), color)
		var mark := 1.0 + warning * (size.x - 2.0)
		draw_line(Vector2(mark, 0), Vector2(mark, size.y), TerminalUI.INK, 1.0)


## Three portion slots in the coffee machine or the cooler.
class Pips extends Control:
	var kind := "coffee"
	var loaded := 0
	var installed := true

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var edge := 22.0
		for index in range(ShopAccount.LOCAL_PORTIONS):
			var origin := Vector2(index * (edge + 4.0), 0)
			var box := Rect2(origin, Vector2(edge, edge))
			draw_rect(box, Color("#0e1a15"))
			draw_rect(box, MonitoringPanel.BEZEL if installed else MonitoringPanel.DARK_LAMP, false, 1.0)
			var full := installed and index < loaded
			var fill := (Color("#c08a52") if kind == "coffee" else Color("#8fc6e0")) if full else MonitoringPanel.DARK_LAMP
			if kind == "coffee":
				draw_rect(Rect2(origin + Vector2(5, 7), Vector2(10, 10)), fill)
				draw_rect(Rect2(origin + Vector2(15, 9), Vector2(3, 5)), fill, false, 1.0)
			else:
				var drop := PackedVector2Array([origin + Vector2(11, 4), origin + Vector2(16, 12), origin + Vector2(14, 17),
					origin + Vector2(8, 17), origin + Vector2(6, 12)])
				draw_colored_polygon(drop, fill)
